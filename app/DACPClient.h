#import <Foundation/Foundation.h>

@interface DACPClient : NSObject {
    NSString *dacpId;
    NSString *activeRemote;
}

@property (nonatomic, copy) NSString *dacpId;
@property (nonatomic, copy) NSString *activeRemote;

- (void)sendCommand:(NSString *)command;

@end
