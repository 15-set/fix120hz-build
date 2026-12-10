// fix120hz · 90Hz 扩展补丁（伴随 dylib，不修改原插件二进制）
// 1. 在「优选帧率」列表里插入 90Hz 选项
// 2. 选中 90 时，把 CADisplay 的 preferredFrameRateRange 强制为 {90,90,90}

#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <QuartzCore/QuartzCore.h>

static NSString *const kF120Domain = @"cn.zqbb.fix120hz";
static BOOL F120Force90 = NO;

#pragma mark - 工具：扫描偏好里是否选中了 90

static BOOL F120Is90(id v) {
    if (!v) return NO;
    if ([v isKindOfClass:[NSNumber class]]) return [((NSNumber *)v) intValue] == 90;
    if ([v isKindOfClass:[NSString class]]) return [((NSString *)v) intValue] == 90;
    return NO;
}

static BOOL F120LooksLikeRate(id v) {
    if ([v isKindOfClass:[NSNumber class]]) {
        int n = [((NSNumber *)v) intValue];
        return n == 24 || n == 30 || n == 48 || n == 60 || n == 90 ||
               n == 96 || n == 100 || n == 110 || n == 120;
    }
    if ([v isKindOfClass:[NSString class]]) {
        int n = [((NSString *)v) intValue];
        return n == 24 || n == 30 || n == 48 || n == 60 || n == 90 ||
               n == 96 || n == 100 || n == 110 || n == 120;
    }
    return NO;
}

static NSDictionary *F120DomainDict(void) {
    NSUserDefaults *d = [[NSUserDefaults alloc] initWithSuiteName:kF120Domain];
    [d synchronize];
    return [d persistentDomainForName:kF120Domain];
}

static BOOL F120Scan90(void) {
    NSDictionary *dom = F120DomainDict();
    for (id v in dom.allValues) {
        if (F120Is90(v)) return YES;
    }
    return NO;
}

#pragma mark - 主动应用 90Hz

static void F120Apply90(void) {
    Class CADisplay = NSClassFromString(@"CADisplay");
    if (!CADisplay) return;
    SEL sel = NSSelectorFromString(@"mainDisplay");
    if (![CADisplay respondsToSelector:sel]) return;
    id main = ((id (*)(id, SEL))objc_msgSend)(CADisplay, sel);
    if (!main) return;
    SEL setSel = @selector(setPreferredFrameRateRange:);
    if (![main respondsToSelector:setSel]) return;

    CAFrameRateRange r = CAFrameRateRangeMake(90.0, 90.0, 90.0);
    NSMethodSignature *sig = [main methodSignatureForSelector:setSel];
    if (!sig) return;
    NSInvocation *inv = [NSInvocation invocationWithMethodSignature:sig];
    inv.target = main;
    inv.selector = setSel;
    [inv setArgument:&r atIndex:2];
    [inv invoke];
    NSLog(@"[fix120hz-90] applied preferredFrameRateRange {90,90,90}");
}

static void F120RefreshAndApply(void) {
    F120Force90 = F120Scan90();
    if (F120Force90) {
        F120Apply90();
    }
}

#pragma mark - 偏好变化观察者

@interface F120Observer : NSObject
@end
@implementation F120Observer
- (void)f120_changed:(NSNotification *)n {
    F120RefreshAndApply();
}
@end

#pragma mark - Hook 1：拦截原插件写刷新率，选中 90 时强制覆盖

static IMP F120OrigSetRange = NULL;

static void F120HookSetRange(id self, SEL _cmd, CAFrameRateRange r) {
    if (F120Force90 &&
        (r.minimum != 90.0 || r.maximum != 90.0 || r.preferred != 90.0)) {
        r = CAFrameRateRangeMake(90.0, 90.0, 90.0);
    }
    if (F120OrigSetRange) {
        ((void (*)(id, SEL, CAFrameRateRange))F120OrigSetRange)(self, _cmd, r);
    }
}

static void F120InstallRangeHook(void) {
    Class c = NSClassFromString(@"CADisplay");
    if (!c) return;
    Method m = class_getInstanceMethod(c, @selector(setPreferredFrameRateRange:));
    if (!m) return;
    F120OrigSetRange = method_getImplementation(m);
    method_setImplementation(m, (IMP)&F120HookSetRange);
    NSLog(@"[fix120hz-90] hooked CADisplay setPreferredFrameRateRange:");
}

#pragma mark - Hook 2：在「优选帧率」列表里插入 90 选项

static IMP F120OrigSetValues = NULL;

static void F120HookSetValues(id self, SEL _cmd, NSArray *values, NSArray *titles) {
    if (values && titles && values.count == titles.count && values.count > 0) {
        BOOL isRateList = NO;
        BOOL has90 = NO;
        for (id v in values) {
            if (F120LooksLikeRate(v)) isRateList = YES;
            if (F120Is90(v)) has90 = YES;
        }
        if (isRateList && !has90) {
            BOOL hzStyle = NO;
            for (id t in titles) {
                if ([t isKindOfClass:[NSString class]] &&
                    [((NSString *)t) localizedCaseInsensitiveContainsString:@"Hz"]) {
                    hzStyle = YES;
                    break;
                }
            }
            NSString *title = hzStyle ? @"90Hz" : @"90";
            NSMutableArray *nv = [values mutableCopy];
            NSMutableArray *nt = [titles mutableCopy];
            NSUInteger idx = nv.count;
            for (NSUInteger i = 0; i < nv.count; i++) {
                if (F120LooksLikeRate(nv[i]) && [nv[i] intValue] > 90) {
                    idx = i;
                    break;
                }
            }
            [nv insertObject:@(90) atIndex:idx];
            [nt insertObject:title atIndex:idx];
            values = nv;
            titles = nt;
            NSLog(@"[fix120hz-90] injected 90 option into rate list");
        }
    }
    if (F120OrigSetValues) {
        ((void (*)(id, SEL, NSArray *, NSArray *))F120OrigSetValues)
            (self, _cmd, values, titles);
    }
}

static void F120InstallValuesHook(void) {
    Class c = NSClassFromString(@"PSSpecifier");
    if (!c) return;
    Method m = class_getInstanceMethod(c, @selector(setValues:titles:));
    if (!m) return;
    F120OrigSetValues = method_getImplementation(m);
    method_setImplementation(m, (IMP)&F120HookSetValues);
    NSLog(@"[fix120hz-90] hooked PSSpecifier setValues:titles:");
}

#pragma mark - 入口

__attribute__((constructor)) static void F120Init(void) {
    @autoreleasepool {
        F120Force90 = F120Scan90();

        F120InstallRangeHook();
        F120InstallValuesHook();

        static F120Observer *obs = nil;
        obs = [[F120Observer alloc] init];
        [[NSNotificationCenter defaultCenter]
            addObserver:obs
            selector:@selector(f120_changed:)
            name:NSUserDefaultsDidChangeNotification
            object:nil];

        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{ F120RefreshAndApply(); });
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(8.0 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{ F120RefreshAndApply(); });
    }
}
