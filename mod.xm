#import <UIKit/UIKit.h>

static NSString *const kModImageURL = @"https://raw.githubusercontent.com/halo505444-ops/my-mod/main/MAMAHALAKAKO.PNG";
static NSString *const kModImageLocalPath = @"/Library/Application Support/my-mod/MAMAHALAKAKO.PNG";
static NSInteger const kModBannerTag = 987654;

@interface ModUltraBannerManager : NSObject
+ (void)startObserving;
+ (void)ensureBannerOnWindow:(UIWindow *)window;
+ (void)ensureBannerOnAllWindows;
@end

@implementation ModUltraBannerManager

+ (UIImage *)loadModImage {
    static UIImage *cachedImage = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        UIImage *img = [UIImage imageWithContentsOfFile:kModImageLocalPath];
        if (!img) {
            img = [UIImage imageNamed:@"MAMAHALAKAKO"];
        }
        if (!img) {
            NSURL *url = [NSURL URLWithString:kModImageURL];
            if (url) {
                NSData *data = [NSData dataWithContentsOfURL:url];
                if (data) {
                    img = [UIImage imageWithData:data];
                }
            }
        }
        cachedImage = img;
    });
    return cachedImage;
}

+ (UIImageView *)buildBannerViewWithImage:(UIImage *)image forWindow:(UIWindow *)window {
    UIImageView *imageView = [[UIImageView alloc] initWithImage:image];
    imageView.tag = kModBannerTag;
    imageView.translatesAutoresizingMaskIntoConstraints = NO;
    imageView.contentMode = UIViewContentModeScaleAspectFit;

    // پشتی شەفاف و بێ ڕێگری لە دەستلێدان
    imageView.backgroundColor = [UIColor clearColor];
    imageView.opaque = NO;
    imageView.layer.backgroundColor = [UIColor clearColor].CGColor;
    imageView.userInteractionEnabled = NO;

    [window addSubview:imageView];
    window.clipsToBounds = NO;

    CGFloat topInset = 0;
    if (@available(iOS 11.0, *)) {
        topInset = window.safeAreaInsets.top;
    }

    CGFloat maxWidth = 180.0;
    CGFloat aspect = (image.size.height > 0) ? (image.size.width / image.size.height) : 1.0;
    CGFloat height = MIN(52.0, maxWidth / MAX(aspect, 0.1));
    CGFloat width = height * aspect;

    [NSLayoutConstraint activateConstraints:@[
        [imageView.centerXAnchor constraintEqualToAnchor:window.centerXAnchor],
        [imageView.topAnchor constraintEqualToAnchor:window.topAnchor constant:MAX(topInset - 6.0, 0.0)],
        [imageView.widthAnchor constraintEqualToConstant:width],
        [imageView.heightAnchor constraintEqualToConstant:height]
    ]];

    return imageView;
}

+ (void)ensureBannerOnWindow:(UIWindow *)window {
    if (!window || ![window isKindOfClass:[UIWindow class]]) return;
    if (CGRectGetWidth(window.bounds) < 50 || CGRectGetHeight(window.bounds) < 50) return;

    dispatch_async(dispatch_get_main_queue(), ^{
        UIView *existing = [window viewWithTag:kModBannerTag];
        if (existing) {
            existing.hidden = NO;
            existing.alpha = 1.0;
            [window bringSubviewToFront:existing];
            return;
        }

        UIImage *cached = [self loadModImage];
        if (cached) {
            UIImageView *view = [self buildBannerViewWithImage:cached forWindow:window];
            [window bringSubviewToFront:view];
            return;
        }

        dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
            UIImage *downloaded = [self loadModImage];
            if (!downloaded) return;
            dispatch_async(dispatch_get_main_queue(), ^{
                if ([window viewWithTag:kModBannerTag]) return;
                UIImageView *view = [self buildBannerViewWithImage:downloaded forWindow:window];
                [window bringSubviewToFront:view];
            });
        });
    });
}

+ (void)ensureBannerOnAllWindows {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (@available(iOS 13.0, *)) {
            for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
                if ([scene isKindOfClass:[UIWindowScene class]]) {
                    for (UIWindow *w in ((UIWindowScene *)scene).windows) {
                        [self ensureBannerOnWindow:w];
                    }
                }
            }
        }
        for (UIWindow *w in [UIApplication sharedApplication].windows) {
            [self ensureBannerOnWindow:w];
        }
    });
}

+ (void)handleWindowNotification:(NSNotification *)note {
    if ([note.object isKindOfClass:[UIWindow class]]) {
        [self ensureBannerOnWindow:note.object];
    } else {
        [self ensureBannerOnAllWindows];
    }
}

+ (void)startObserving {
    NSNotificationCenter *center = [NSNotificationCenter defaultCenter];
    [center addObserver:self selector:@selector(handleWindowNotification:) name:UIWindowDidBecomeVisibleNotification object:nil];
    [center addObserver:self selector:@selector(handleWindowNotification:) name:UIWindowDidBecomeKeyNotification object:nil];
    [center addObserver:self selector:@selector(handleWindowNotification:) name:UIApplicationDidBecomeActiveNotification object:nil];

    [self ensureBannerOnAllWindows];

    // پشکنینی دووبارە بۆ ئەو پەنجەرانەی دواتر دروست دەبن یان نوێ دەکرێنەوە
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [self ensureBannerOnAllWindows];
    });
}

@end

%hook UIWindow

- (instancetype)initWithFrame:(CGRect)frame {
    UIWindow *window = %orig;
    [ModUltraBannerManager ensureBannerOnWindow:window];
    return window;
}

- (instancetype)initWithWindowScene:(UIWindowScene *)windowScene API_AVAILABLE(ios(13.0)) {
    UIWindow *window = %orig;
    [ModUltraBannerManager ensureBannerOnWindow:window];
    return window;
}

- (void)makeKeyAndVisible {
    %orig;
    [ModUltraBannerManager ensureBannerOnWindow:self];
}

- (void)becomeKeyWindow {
    %orig;
    [ModUltraBannerManager ensureBannerOnWindow:self];
}

- (void)setHidden:(BOOL)hidden {
    %orig;
    if (!hidden) {
        [ModUltraBannerManager ensureBannerOnWindow:self];
    }
}

- (void)didAddSubview:(UIView *)subview {
    %orig;
    if (subview.tag != kModBannerTag) {
        UIView *banner = [self viewWithTag:kModBannerTag];
        if (banner) {
            [self bringSubviewToFront:banner];
        }
    }
}

%end

%ctor {
    NSLog(@"[my-mod] Ultra global mod.xm loaded");
    %init;
    [ModUltraBannerManager startObserving];
}
