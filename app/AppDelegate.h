#import <UIKit/UIKit.h>
#import "MetadataReader.h"
#import "DACPClient.h"

@interface TouchDetectWindow : UIWindow {
    id touchDelegate;
}
@property (nonatomic, assign) id touchDelegate;
@end

@interface AppDelegate : NSObject <UIApplicationDelegate, MetadataReaderDelegate> {
    TouchDetectWindow *window;
    UILabel *statusLabel;
    UILabel *ipLabel;
    UIImageView *artworkView;
    UILabel *titleLabel;
    UILabel *artistLabel;
    UILabel *albumLabel;
    UIButton *prevButton;
    UIButton *playPauseButton;
    UIButton *nextButton;
    UIView *dimOverlay;
    NSTimer *dimTimer;
    MetadataReader *metadataReader;
    DACPClient *dacpClient;
    BOOL isPlaying;
    BOOL isDimmed;
}

- (void)userDidTouchScreen;

@end
