#import "DACPClient.h"
#include <dns_sd.h>
#include <netdb.h>
#include <sys/socket.h>
#include <arpa/inet.h>
#include <unistd.h>

typedef struct {
    int done;
    char host[256];
    uint16_t port;
} DACPResolveCtx;

static void resolveCallback(DNSServiceRef sdRef,
                            DNSServiceFlags flags,
                            uint32_t interfaceIndex,
                            DNSServiceErrorType errorCode,
                            const char *fullname,
                            const char *hosttarget,
                            uint16_t port,
                            uint16_t txtLen,
                            const unsigned char *txtRecord,
                            void *context) {
    (void)sdRef; (void)flags; (void)interfaceIndex; (void)fullname;
    (void)txtLen; (void)txtRecord;
    DACPResolveCtx *ctx = (DACPResolveCtx *)context;
    if (errorCode == kDNSServiceErr_NoError && hosttarget) {
        snprintf(ctx->host, sizeof(ctx->host), "%s", hosttarget);
        ctx->port = ntohs(port);
    }
    ctx->done = 1;
}

@implementation DACPClient

@synthesize dacpId;
@synthesize activeRemote;

- (void)dealloc {
    [dacpId release];
    [activeRemote release];
    [super dealloc];
}

- (void)sendCommandInBackground:(NSDictionary *)params {
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    NSString *cmd = [params objectForKey:@"cmd"];
    NSString *did = [params objectForKey:@"dacpId"];
    NSString *ar = [params objectForKey:@"activeRemote"];

    if (!cmd || !did || [did length] == 0) {
        [pool release];
        return;
    }

    NSString *serviceName = [NSString stringWithFormat:@"iTunes_Ctrl_%@", did];
    DACPResolveCtx ctx;
    memset(&ctx, 0, sizeof(ctx));

    DNSServiceRef sdRef = NULL;
    DNSServiceErrorType err = DNSServiceResolve(&sdRef, 0, 0,
                                                [serviceName UTF8String],
                                                "_dacp._tcp", "local.",
                                                resolveCallback, &ctx);
    if (err == kDNSServiceErr_NoError && sdRef) {
        int fd = DNSServiceRefSockFD(sdRef);
        for (int i = 0; i < 15 && !ctx.done; i++) {
            fd_set rfds;
            FD_ZERO(&rfds);
            FD_SET(fd, &rfds);
            struct timeval tv = {0, 100000};
            if (select(fd + 1, &rfds, NULL, NULL, &tv) > 0) {
                DNSServiceProcessResult(sdRef);
            }
        }
        DNSServiceRefDeallocate(sdRef);
    }

    if (ctx.port > 0 && ctx.host[0] != '\0') {
        struct addrinfo hints, *res = NULL;
        memset(&hints, 0, sizeof(hints));
        hints.ai_family = AF_INET;
        hints.ai_socktype = SOCK_STREAM;
        char portStr[16];
        snprintf(portStr, sizeof(portStr), "%u", ctx.port);
        if (getaddrinfo(ctx.host, portStr, &hints, &res) == 0 && res) {
            int sock = socket(res->ai_family, res->ai_socktype, res->ai_protocol);
            if (sock >= 0) {
                struct timeval tv = {2, 0};
                setsockopt(sock, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof(tv));
                setsockopt(sock, SOL_SOCKET, SO_SNDTIMEO, &tv, sizeof(tv));
                if (connect(sock, res->ai_addr, res->ai_addrlen) == 0) {
                    char req[512];
                    snprintf(req, sizeof(req),
                             "GET /ctrl-int/1/%s HTTP/1.1\r\n"
                             "Host: %s:%u\r\n"
                             "Active-Remote: %s\r\n"
                             "Connection: close\r\n\r\n",
                             [cmd UTF8String], ctx.host, ctx.port,
                             ar ? [ar UTF8String] : "0");
                    send(sock, req, strlen(req), 0);
                    char buf[256];
                    recv(sock, buf, sizeof(buf), 0);
                }
                close(sock);
            }
            freeaddrinfo(res);
        }
    }

    [pool release];
}

- (void)sendCommand:(NSString *)command {
    if (!dacpId || [dacpId length] == 0) return;
    NSDictionary *params = [NSDictionary dictionaryWithObjectsAndKeys:
                            command, @"cmd",
                            dacpId, @"dacpId",
                            activeRemote ? activeRemote : @"0", @"activeRemote",
                            nil];
    [NSThread detachNewThreadSelector:@selector(sendCommandInBackground:)
                             toTarget:self
                           withObject:params];
}

@end
