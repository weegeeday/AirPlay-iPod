#import "AppDelegate.h"
#import <QuartzCore/QuartzCore.h>
#include <ifaddrs.h>
#include <arpa/inet.h>
#include <dlfcn.h>

typedef void (*GSEventSetBacklightLevelFn)(float);
typedef void (*SBSUndimScreenFn)(void);

static GSEventSetBacklightLevelFn pGSEventSetBacklightLevel = NULL;
static SBSUndimScreenFn pSBSUndimScreen = NULL;

static void initScreenAPIs(void) {
    static BOOL initialized = NO;
    if (initialized) return;
    initialized = YES;
    void *gs = dlopen("/System/Library/PrivateFrameworks/GraphicsServices.framework/GraphicsServices", RTLD_LAZY);
    if (gs) {
        pGSEventSetBacklightLevel = (GSEventSetBacklightLevelFn)dlsym(gs, "GSEventSetBacklightLevel");
    }
    void *sbs = dlopen("/System/Library/PrivateFrameworks/SpringBoardServices.framework/SpringBoardServices", RTLD_LAZY);
    if (sbs) {
        pSBSUndimScreen = (SBSUndimScreenFn)dlsym(sbs, "SBSUndimScreen");
    }
}

static void setBacklight(float level) {
    initScreenAPIs();
    if (pGSEventSetBacklightLevel) {
        pGSEventSetBacklightLevel(level);
    }
}

static void undimScreen(void) {
    initScreenAPIs();
    if (pSBSUndimScreen) {
        pSBSUndimScreen();
    }
}

static NSString *localWiFiIP(void) {
    NSString *address = @"No Wi-Fi";
    struct ifaddrs *interfaces = NULL;
    if (getifaddrs(&interfaces) == 0) {
        for (struct ifaddrs *addr = interfaces; addr != NULL; addr = addr->ifa_next) {
            if (addr->ifa_addr && addr->ifa_addr->sa_family == AF_INET) {
                if (strcmp(addr->ifa_name, "en0") == 0) {
                    char buf[INET_ADDRSTRLEN];
                    struct sockaddr_in *sin = (struct sockaddr_in *)addr->ifa_addr;
                    if (inet_ntop(AF_INET, &sin->sin_addr, buf, sizeof(buf))) {
                        address = [NSString stringWithUTF8String:buf];
                    }
                    break;
                }
            }
        }
        freeifaddrs(interfaces);
    }
    return address;
}

@implementation TouchDetectWindow
@synthesize touchDelegate;

- (void)sendEvent:(UIEvent *)event {
    if (event.type == UIEventTypeTouches) {
        NSSet *touches = [event allTouches];
        for (UITouch *t in touches) {
            if (t.phase == UITouchPhaseBegan) {
                [touchDelegate userDidTouchScreen];
                break;
            }
        }
    }
    [super sendEvent:event];
}
@end

@implementation AppDelegate

- (UIButton *)makeControlButtonWithTitle:(NSString *)title frame:(CGRect)frame action:(SEL)action primary:(BOOL)primary {
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeCustom];
    btn.frame = frame;
    [btn setTitle:title forState:UIControlStateNormal];
    [btn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [btn setTitleColor:[UIColor lightGrayColor] forState:UIControlStateHighlighted];
    btn.titleLabel.font = [UIFont boldSystemFontOfSize:(primary ? 17.0f : 18.0f)];
    btn.backgroundColor = primary
        ? [UIColor colorWithRed:0.133f green:0.455f blue:0.878f alpha:1.0f]
        : [UIColor colorWithRed:0.110f green:0.125f blue:0.161f alpha:1.0f];
    btn.layer.cornerRadius = 12.0f;
    btn.layer.masksToBounds = YES;
    [btn addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return btn;
}

- (void)applicationDidFinishLaunching:(UIApplication *)application {
    [application setStatusBarStyle:UIStatusBarStyleBlackOpaque];
    [application setIdleTimerDisabled:NO];

    window = [[TouchDetectWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];
    window.touchDelegate = self;
    window.backgroundColor = [UIColor colorWithRed:0.043f green:0.051f blue:0.071f alpha:1.0f];

    // Top minimal bar
    statusLabel = [[UILabel alloc] initWithFrame:CGRectMake(16, 24, 110, 22)];
    statusLabel.text = @"● Ready";
    statusLabel.textColor = [UIColor colorWithRed:0.298f green:0.851f blue:0.392f alpha:1.0f];
    statusLabel.backgroundColor = [UIColor clearColor];
    statusLabel.font = [UIFont boldSystemFontOfSize:12.0f];
    [window addSubview:statusLabel];

    ipLabel = [[UILabel alloc] initWithFrame:CGRectMake(120, 24, 184, 22)];
    ipLabel.text = [NSString stringWithFormat:@"iPod Dock • %@", localWiFiIP()];
    ipLabel.textColor = [UIColor colorWithRed:0.42f green:0.45f blue:0.50f alpha:1.0f];
    ipLabel.backgroundColor = [UIColor clearColor];
    ipLabel.textAlignment = UITextAlignmentRight;
    ipLabel.font = [UIFont systemFontOfSize:11.0f];
    [window addSubview:ipLabel];

    // Hero Album Art (252x252 centered)
    artworkView = [[UIImageView alloc] initWithFrame:CGRectMake(34, 56, 252, 252)];
    artworkView.backgroundColor = [UIColor colorWithRed:0.090f green:0.102f blue:0.129f alpha:1.0f];
    artworkView.contentMode = UIViewContentModeScaleAspectFill;
    artworkView.clipsToBounds = YES;
    artworkView.layer.cornerRadius = 10.0f;
    artworkView.layer.masksToBounds = YES;
    [window addSubview:artworkView];

    // Centered Song Info
    titleLabel = [[UILabel alloc] initWithFrame:CGRectMake(20, 322, 280, 26)];
    titleLabel.text = @"Waiting for AirPlay...";
    titleLabel.textColor = [UIColor whiteColor];
    titleLabel.backgroundColor = [UIColor clearColor];
    titleLabel.textAlignment = UITextAlignmentCenter;
    titleLabel.font = [UIFont boldSystemFontOfSize:20.0f];
    [window addSubview:titleLabel];

    artistLabel = [[UILabel alloc] initWithFrame:CGRectMake(20, 352, 280, 22)];
    artistLabel.text = @"Select \"iPod Dock\"";
    artistLabel.textColor = [UIColor colorWithRed:0.576f green:0.773f blue:0.992f alpha:1.0f];
    artistLabel.backgroundColor = [UIColor clearColor];
    artistLabel.textAlignment = UITextAlignmentCenter;
    artistLabel.font = [UIFont systemFontOfSize:15.0f];
    [window addSubview:artistLabel];

    albumLabel = [[UILabel alloc] initWithFrame:CGRectMake(20, 376, 280, 20)];
    albumLabel.text = @"";
    albumLabel.textColor = [UIColor colorWithRed:0.545f green:0.576f blue:0.631f alpha:1.0f];
    albumLabel.backgroundColor = [UIColor clearColor];
    albumLabel.textAlignment = UITextAlignmentCenter;
    albumLabel.font = [UIFont systemFontOfSize:13.0f];
    [window addSubview:albumLabel];

    // Lower Transport Controls
    prevButton = [[self makeControlButtonWithTitle:@"|<"
                                           frame:CGRectMake(20, 410, 76, 52)
                                          action:@selector(onPrev:)
                                         primary:NO] retain];
    playPauseButton = [[self makeControlButtonWithTitle:@"Play"
                                                frame:CGRectMake(108, 410, 104, 52)
                                               action:@selector(onPlayPause:)
                                              primary:YES] retain];
    nextButton = [[self makeControlButtonWithTitle:@">|"
                                           frame:CGRectMake(224, 410, 76, 52)
                                          action:@selector(onNext:)
                                         primary:NO] retain];
    [window addSubview:prevButton];
    [window addSubview:playPauseButton];
    [window addSubview:nextButton];

    // Dimming overlay (non-interactive, sits on top when auto-dimmed)
    dimOverlay = [[UIView alloc] initWithFrame:[[UIScreen mainScreen] bounds]];
    dimOverlay.backgroundColor = [UIColor blackColor];
    dimOverlay.alpha = 0.0f;
    dimOverlay.userInteractionEnabled = NO;
    [window addSubview:dimOverlay];

    [window makeKeyAndVisible];

    dacpClient = [[DACPClient alloc] init];
    metadataReader = [[MetadataReader alloc] init];
    metadataReader.delegate = self;
    [metadataReader start];
}

- (void)cancelDimTimer {
    if (dimTimer) {
        [dimTimer invalidate];
        [dimTimer release];
        dimTimer = nil;
    }
}

- (void)scheduleDimTimer {
    [self cancelDimTimer];
    dimTimer = [[NSTimer scheduledTimerWithTimeInterval:15.0
                                                 target:self
                                               selector:@selector(dimScreenNow:)
                                               userInfo:nil
                                                repeats:NO] retain];
}

- (void)brightenForPlayback {
    isDimmed = NO;
    undimScreen();
    setBacklight(0.85f);
    [UIView beginAnimations:@"undim" context:NULL];
    [UIView setAnimationDuration:0.25];
    dimOverlay.alpha = 0.0f;
    [UIView commitAnimations];
    [self scheduleDimTimer];
}

- (void)dimScreenNow:(NSTimer *)timer {
    (void)timer;
    if (!isPlaying) return;
    isDimmed = YES;
    setBacklight(0.15f);
    [UIView beginAnimations:@"dim" context:NULL];
    [UIView setAnimationDuration:0.6];
    dimOverlay.alpha = 0.55f;
    [UIView commitAnimations];
}

- (void)userDidTouchScreen {
    if (isPlaying) {
        [self brightenForPlayback];
    }
}

- (void)applicationDidBecomeActive:(UIApplication *)application {
    (void)application;
    ipLabel.text = [NSString stringWithFormat:@"iPod Dock • %@", localWiFiIP()];
}

- (void)onPrev:(id)sender {
    (void)sender;
    [dacpClient sendCommand:@"previtem"];
}

- (void)onPlayPause:(id)sender {
    (void)sender;
    [dacpClient sendCommand:@"playpause"];
}

- (void)onNext:(id)sender {
    (void)sender;
    [dacpClient sendCommand:@"nextitem"];
}

- (void)metadataDidUpdate:(NSDictionary *)info {
    NSString *st = [info objectForKey:@"status"];
    BOOL nowPlaying = [st isEqualToString:@"Playing"];

    if (nowPlaying && !isPlaying) {
        isPlaying = YES;
        [[UIApplication sharedApplication] setIdleTimerDisabled:YES];
        [self brightenForPlayback];
    } else if (!nowPlaying && isPlaying) {
        isPlaying = NO;
        isDimmed = NO;
        [self cancelDimTimer];
        setBacklight(0.75f);
        dimOverlay.alpha = 0.0f;
        [[UIApplication sharedApplication] setIdleTimerDisabled:NO];
    }

    if (nowPlaying) {
        statusLabel.text = @"● Playing";
        statusLabel.textColor = [UIColor colorWithRed:0.298f green:0.761f blue:1.0f alpha:1.0f];
        [playPauseButton setTitle:@"Pause" forState:UIControlStateNormal];
    } else {
        statusLabel.text = @"● Ready";
        statusLabel.textColor = [UIColor colorWithRed:0.298f green:0.851f blue:0.392f alpha:1.0f];
        [playPauseButton setTitle:@"Play" forState:UIControlStateNormal];
    }

    NSString *title = [info objectForKey:@"title"];
    NSString *artist = [info objectForKey:@"artist"];
    NSString *album = [info objectForKey:@"album"];

    if (nowPlaying) {
        titleLabel.text = (title && [title length] > 0) ? title : @"AirPlay Connected";
        artistLabel.text = (artist && [artist length] > 0) ? artist : @"";
        albumLabel.text = (album && [album length] > 0) ? album : @"";
    } else {
        titleLabel.text = @"Waiting for AirPlay...";
        artistLabel.text = @"Select \"iPod Dock\"";
        albumLabel.text = @"";
    }

    NSString *did = [info objectForKey:@"dacpId"];
    NSString *ar = [info objectForKey:@"activeRemote"];
    if (did) dacpClient.dacpId = did;
    if (ar) dacpClient.activeRemote = ar;

    NSData *artData = [info objectForKey:@"artwork"];
    if (artData && [artData length] > 0) {
        UIImage *img = [UIImage imageWithData:artData];
        if (img) {
            artworkView.image = img;
        }
    } else {
        artworkView.image = nil;
    }
}

- (void)dealloc {
    [self cancelDimTimer];
    [metadataReader stop];
    [metadataReader release];
    [dacpClient release];
    [statusLabel release];
    [ipLabel release];
    [artworkView release];
    [titleLabel release];
    [artistLabel release];
    [albumLabel release];
    [prevButton release];
    [playPauseButton release];
    [nextButton release];
    [dimOverlay release];
    [window release];
    [super dealloc];
}

@end
