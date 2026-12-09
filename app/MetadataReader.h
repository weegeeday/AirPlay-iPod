#import <Foundation/Foundation.h>

@protocol MetadataReaderDelegate <NSObject>
- (void)metadataDidUpdate:(NSDictionary *)info;
@end

@interface MetadataReader : NSObject {
    id<MetadataReaderDelegate> delegate;
    BOOL running;
    NSThread *workerThread;
    NSMutableDictionary *state;
}

@property (nonatomic, assign) id<MetadataReaderDelegate> delegate;

- (void)start;
- (void)stop;

@end
