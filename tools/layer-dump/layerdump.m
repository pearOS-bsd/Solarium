// BSD-2-Clause. layer-dump: a dylib loaded into a running AppKit program (DYLD_INSERT_LIBRARIES) that writes, on SIGUSR1,
// the view hierarchy and the Core Animation layer tree of every window to /tmp/layerdump-<pid>.txt: class, frame, corner
// radius, background, filters with their input values, SDF effects, and every property of backdrop / glass / material
// layers.  Used to read where a Mac program takes its material from (Solarium, ControlCenter).
// Build on the Mac: clang -fobjc-arc -dynamiclib -o layerdump.dylib layerdump.m -framework Cocoa -framework QuartzCore
#import <Cocoa/Cocoa.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#include <signal.h>

static void Dump(NSMutableString *s, NSString *indent, NSString *title, id obj) {
    // all Objective-C properties of obj (class chain up to NSObject) with their current values
    for (Class c = [obj class]; c && c != [NSObject class]; c = class_getSuperclass(c)) {
        unsigned n = 0; objc_property_t *pl = class_copyPropertyList(c, &n);
        for (unsigned i = 0; i < n; i++) {
            NSString *k = @(property_getName(pl[i])); id v = nil;
            @try { v = [obj valueForKey:k]; } @catch (id e) { v = @"<unreadable>"; }
            NSString *vs = v ? [[[v description] stringByReplacingOccurrencesOfString:@"\n" withString:@" "] copy] : @"nil";
            if (vs.length > 300) vs = [[vs substringToIndex:300] stringByAppendingString:@"..."];
            [s appendFormat:@"%@%@.%@ = %@\n", indent, title, k, vs];
        }
        free(pl);
    }
}

static void DumpEffect(NSMutableString *s, NSString *ind, id e, int depth) {
    if (depth > 6) return;
    NSString *i2 = [ind stringByAppendingString:[@"" stringByPaddingToLength:2 + depth*2 withString:@" " startingAtIndex:0]];
    [s appendFormat:@"%@effect <%@>\n", i2, NSStringFromClass([e class])];
    Dump(s, [i2 stringByAppendingString:@"  "], @"effect", e);
    for (Class c = [e class]; c && c != [NSObject class]; c = class_getSuperclass(c)) {   // nested effects
        unsigned n = 0; objc_property_t *pl = class_copyPropertyList(c, &n);
        for (unsigned k = 0; k < n; k++) { id v = nil; @try { v = [e valueForKey:@(property_getName(pl[k]))]; } @catch (id x) {}
            NSArray *arr = [v isKindOfClass:[NSArray class]] ? v : (v ? @[v] : @[]);
            for (id sub in arr) if ([NSStringFromClass([sub class]) hasPrefix:@"CASDF"] && sub != e) DumpEffect(s, ind, sub, depth + 1); }
        free(pl);
    }
}

static void DumpLayer(NSMutableString *s, CALayer *l, int depth) {
    NSString *ind = [@"" stringByPaddingToLength:depth*2 withString:@" " startingAtIndex:0];
    [s appendFormat:@"%@<%@> name=%@ frame=%@ cornerRadius=%g curve=%@ opacity=%g bg=%@ delegate=%@ hidden=%d\n", ind, NSStringFromClass([l class]), l.name, NSStringFromRect(l.frame), l.cornerRadius, l.cornerCurve, l.opacity, l.backgroundColor ? [[(__bridge id)l.backgroundColor description] stringByReplacingOccurrencesOfString:@"\n" withString:@" "] : @"-", l.delegate ? NSStringFromClass([(id)l.delegate class]) : @"-", l.hidden];
    NSArray *lists = @[@"filters", @"backgroundFilters"];
    for (NSString *name in lists) {
        NSArray *fs = [l valueForKey:name];
        for (id f in fs) {
            [s appendFormat:@"%@  %@: %@\n", ind, name, f];
            @try {
                NSArray *ks = [f respondsToSelector:NSSelectorFromString(@"inputKeys")] ? [f valueForKey:@"inputKeys"] : nil;
                for (NSString *k in ks) { id v = nil; @try { v = [f valueForKey:k]; } @catch (id e) {}
                    NSString *vs = v ? [[v description] stringByReplacingOccurrencesOfString:@"\n" withString:@" "] : @"nil";
                    if ([v isKindOfClass:[NSData class]] || ([v isKindOfClass:[NSValue class]] && strcmp([(NSValue *)v objCType], @encode(float[20])) != 0 && [v respondsToSelector:@selector(getValue:size:)] && strlen([(NSValue *)v objCType]) > 8)) {
                        NSData *d = [v isKindOfClass:[NSData class]] ? v : nil;
                        if (!d) { NSUInteger sz = 0; NSGetSizeAndAlignment([(NSValue *)v objCType], &sz, NULL); NSMutableData *m = [NSMutableData dataWithLength:sz]; [(NSValue *)v getValue:m.mutableBytes size:sz]; d = m; }
                        if (d.length % 4 == 0 && d.length <= 256) { NSMutableString *fl = [NSMutableString string]; const float *fp = d.bytes; for (NSUInteger q = 0; q < d.length / 4; q++) [fl appendFormat:@"%s%g", q ? " " : "", fp[q]]; vs = [NSString stringWithFormat:@"floats(%@)", fl]; }
                    }
                    [s appendFormat:@"%@    %@ = %@\n", ind, k, vs]; }
            } @catch (id e) {}
        }
    }
    if (l.compositingFilter) [s appendFormat:@"%@  compositingFilter: %@\n", ind, l.compositingFilter];
    for (NSString *key in @[@"effect", @"effects"]) {   // CASDFLayer.effect (and arrays of effects)
        if (![l respondsToSelector:NSSelectorFromString(key)]) continue;
        id v = [l valueForKey:key]; NSArray *es = [v isKindOfClass:[NSArray class]] ? v : (v ? @[v] : @[]);
        for (id e in es) DumpEffect(s, ind, e, 0);
    }
    NSString *cn = NSStringFromClass([l class]); if (depth == 0 || [cn hasPrefix:@"CASDF"] || [cn containsString:@"Glass"] || [cn containsString:@"Backdrop"] || [cn containsString:@"Material"] || [cn containsString:@"Portal"]) Dump(s, [ind stringByAppendingString:@"  "], @"layer", l);
    for (CALayer *c in l.sublayers) DumpLayer(s, c, depth + 1);
}

static void DumpView(NSMutableString *s, NSView *v, int depth) {
    NSString *ind = [@"" stringByPaddingToLength:depth*2 withString:@" " startingAtIndex:0];
    [s appendFormat:@"%@[%@] frame=%@ layer=%@%@\n", ind, NSStringFromClass([v class]), NSStringFromRect(v.frame), v.layer ? NSStringFromClass([v.layer class]) : @"-", v.hidden ? @" hidden" : @""];
    NSString *cn = NSStringFromClass([v class]);
    if ([cn containsString:@"Glass"] || [cn containsString:@"Visual"] || [cn containsString:@"Material"] || [cn containsString:@"Backdrop"]) Dump(s, [ind stringByAppendingString:@"  "], @"view", v);
    for (NSView *c in v.subviews) DumpView(s, c, depth + 1);
}

static void DumpAll(void) {
    NSMutableString *s = [NSMutableString string];
    for (NSWindow *w in [NSApp windows]) {
        [s appendFormat:@"=== window %ld <%@> frame=%@ level=%ld visible=%d title=%@\n", (long)w.windowNumber, NSStringFromClass([w class]), NSStringFromRect(w.frame), (long)w.level, w.isVisible, w.title];
        NSView *top = w.contentView.superview ?: w.contentView;
        [s appendString:@"--- views\n"]; DumpView(s, top, 0);
        [s appendString:@"--- layers\n"]; if (top.layer) DumpLayer(s, top.layer, 0);
    }
    [s writeToFile:[NSString stringWithFormat:@"/tmp/layerdump-%d.txt", getpid()] atomically:YES encoding:NSUTF8StringEncoding error:NULL];
}

__attribute__((constructor)) static void start(void) {
    signal(SIGUSR1, SIG_IGN);
    dispatch_source_t src = dispatch_source_create(DISPATCH_SOURCE_TYPE_SIGNAL, SIGUSR1, 0, dispatch_get_main_queue());
    dispatch_source_set_event_handler(src, ^{ DumpAll(); });
    dispatch_resume(src);
    static dispatch_source_t keep; keep = src;
}
