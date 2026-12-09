#import "MetadataReader.h"
#include <fcntl.h>
#include <unistd.h>
#include <errno.h>
#include <sys/select.h>

static NSData *decodeBase64(NSString *str) {
    static const signed char tbl[256] = {
        -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,
        -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,
        -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,62,-1,-1,-1,63,
        52,53,54,55,56,57,58,59,60,61,-1,-1,-1,-1,-1,-1,
        -1, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9,10,11,12,13,14,
        15,16,17,18,19,20,21,22,23,24,25,-1,-1,-1,-1,-1,
        -1,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,
        41,42,43,44,45,46,47,48,49,50,51,-1,-1,-1,-1,-1,
        -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,
        -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,
        -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,
        -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,
        -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,
        -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,
        -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,
        -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1
    };
    const char *s = [str UTF8String];
    if (!s) return nil;
    NSMutableData *out = [NSMutableData dataWithCapacity:strlen(s) * 3 / 4 + 4];
    uint32_t buf = 0;
    int bits = 0;
    for (; *s; s++) {
        unsigned char c = (unsigned char)*s;
        if (c == '=') break;
        signed char v = tbl[c];
        if (v < 0) continue;
        buf = (buf << 6) | (uint32_t)v;
        bits += 6;
        if (bits >= 8) {
            bits -= 8;
            uint8_t b = (uint8_t)((buf >> bits) & 0xFF);
            [out appendBytes:&b length:1];
        }
    }
    return out;
}

static NSString *hexTagToFourCC(NSString *hex) {
    if ([hex length] != 8) return hex;
    unsigned int val = 0;
    NSScanner *sc = [NSScanner scannerWithString:hex];
    if (![sc scanHexInt:&val]) return hex;
    char c[5];
    c[0] = (char)((val >> 24) & 0xFF);
    c[1] = (char)((val >> 16) & 0xFF);
    c[2] = (char)((val >> 8) & 0xFF);
    c[3] = (char)(val & 0xFF);
    c[4] = '\0';
    return [NSString stringWithUTF8String:c];
}

static NSString *extractTag(NSString *xml, NSString *tag) {
    NSString *open = [NSString stringWithFormat:@"<%@", tag];
    NSRange r1 = [xml rangeOfString:open];
    if (r1.location == NSNotFound) return nil;
    NSRange gt = [xml rangeOfString:@">" options:0 range:NSMakeRange(r1.location, [xml length] - r1.location)];
    if (gt.location == NSNotFound) return nil;
    NSString *close = [NSString stringWithFormat:@"</%@>", tag];
    NSUInteger start = gt.location + 1;
    NSRange r2 = [xml rangeOfString:close options:0 range:NSMakeRange(start, [xml length] - start)];
    if (r2.location == NSNotFound) return nil;
    return [xml substringWithRange:NSMakeRange(start, r2.location - start)];
}

@implementation MetadataReader

@synthesize delegate;

- (id)init {
    self = [super init];
    if (self) {
        state = [[NSMutableDictionary alloc] init];
        [state setObject:@"Ready" forKey:@"status"];
    }
    return self;
}

- (void)dealloc {
    [self stop];
    [state release];
    [super dealloc];
}

- (void)start {
    if (running) return;
    running = YES;
    workerThread = [[NSThread alloc] initWithTarget:self selector:@selector(readLoop) object:nil];
    [workerThread start];
}

- (void)stop {
    running = NO;
    [workerThread release];
    workerThread = nil;
}

- (void)notifyMain:(NSDictionary *)snapshot {
    if (delegate && [delegate respondsToSelector:@selector(metadataDidUpdate:)]) {
        [delegate metadataDidUpdate:snapshot];
    }
}

- (void)processItem:(NSString *)itemXml {
    NSString *typeHex = extractTag(itemXml, @"type");
    NSString *codeHex = extractTag(itemXml, @"code");
    if (!typeHex || !codeHex) return;

    NSString *type = hexTagToFourCC(typeHex);
    NSString *code = hexTagToFourCC(codeHex);
    NSString *b64 = extractTag(itemXml, @"data");
    NSData *data = b64 ? decodeBase64(b64) : nil;
    NSString *strVal = nil;
    if (data && [data length] > 0) {
        strVal = [[[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] autorelease];
    }

    BOOL changed = NO;
    if ([type isEqualToString:@"core"]) {
        if ([code isEqualToString:@"minm"] && strVal) {
            [state setObject:strVal forKey:@"title"];
            changed = YES;
        } else if ([code isEqualToString:@"asar"] && strVal) {
            [state setObject:strVal forKey:@"artist"];
            changed = YES;
        } else if ([code isEqualToString:@"asal"] && strVal) {
            [state setObject:strVal forKey:@"album"];
            changed = YES;
        }
    } else if ([type isEqualToString:@"ssnc"]) {
        if ([code isEqualToString:@"pbeg"]) {
            [state setObject:@"Playing" forKey:@"status"];
            changed = YES;
        } else if ([code isEqualToString:@"prsm"]) {
            [state setObject:@"Playing" forKey:@"status"];
            changed = YES;
        } else if ([code isEqualToString:@"pend"] || [code isEqualToString:@"disc"]) {
            [state removeAllObjects];
            [state setObject:@"Ready" forKey:@"status"];
            changed = YES;
        } else if ([code isEqualToString:@"snua"] && strVal) {
            [state setObject:strVal forKey:@"sender"];
            changed = YES;
        } else if ([code isEqualToString:@"daid"] && strVal) {
            [state setObject:strVal forKey:@"dacpId"];
            changed = YES;
        } else if ([code isEqualToString:@"acre"] && strVal) {
            [state setObject:strVal forKey:@"activeRemote"];
            changed = YES;
        } else if ([code isEqualToString:@"pvol"] && strVal) {
            [state setObject:strVal forKey:@"volume"];
            changed = YES;
        } else if ([code isEqualToString:@"PICT"]) {
            if (data && [data length] > 0) {
                [state setObject:data forKey:@"artwork"];
            } else {
                [state removeObjectForKey:@"artwork"];
            }
            changed = YES;
        }
    }

    if (changed) {
        NSDictionary *snapshot = [[state copy] autorelease];
        [self performSelectorOnMainThread:@selector(notifyMain:) withObject:snapshot waitUntilDone:NO];
    }
}

- (void)readLoop {
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    NSMutableString *buffer = [[NSMutableString alloc] init];
    const char *pipePath = "/tmp/shairport-sync-metadata";

    while (running) {
        int fd = open(pipePath, O_RDONLY | O_NONBLOCK);
        if (fd < 0) {
            usleep(500000);
            continue;
        }

        while (running) {
            fd_set rfds;
            FD_ZERO(&rfds);
            FD_SET(fd, &rfds);
            struct timeval tv;
            tv.tv_sec = 0;
            tv.tv_usec = 500000;
            int sel = select(fd + 1, &rfds, NULL, NULL, &tv);
            if (sel < 0) {
                if (errno == EINTR) continue;
                break;
            }
            if (sel == 0) continue;

            char tmp[4096];
            ssize_t n = read(fd, tmp, sizeof(tmp));
            if (n > 0) {
                NSString *chunk = [[NSString alloc] initWithBytes:tmp length:(NSUInteger)n encoding:NSUTF8StringEncoding];
                if (chunk) {
                    [buffer appendString:chunk];
                    [chunk release];
                }
                while (YES) {
                    NSRange endRange = [buffer rangeOfString:@"</item>"];
                    if (endRange.location == NSNotFound) break;
                    NSRange startRange = [buffer rangeOfString:@"<item>"];
                    if (startRange.location != NSNotFound && startRange.location < endRange.location) {
                        NSUInteger len = (endRange.location + endRange.length) - startRange.location;
                        NSString *item = [buffer substringWithRange:NSMakeRange(startRange.location, len)];
                        [self processItem:item];
                    }
                    [buffer deleteCharactersInRange:NSMakeRange(0, endRange.location + endRange.length)];
                }
                if ([buffer length] > 2 * 1024 * 1024) {
                    [buffer setString:@""];
                }
            } else if (n == 0) {
                usleep(200000);
            } else if (errno != EAGAIN && errno != EINTR) {
                break;
            }
        }
        close(fd);
    }

    [buffer release];
    [pool release];
}

@end
