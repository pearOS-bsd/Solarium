// toolbar probe: SIGUSR2 -> /tmp/tbprobe-<pid>.txt : toolbar, items (all properties and ivars), item views, popup cells, symbol images
#import <Cocoa/Cocoa.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <signal.h>

static NSString *Short(id v) {
    NSString *s = v ? [[v description] stringByReplacingOccurrencesOfString:@"\n" withString:@" "] : @"nil";
    return s.length > 240 ? [[s substringToIndex:240] stringByAppendingString:@"..."] : s;
}
static void Dump(NSMutableString *s, NSString *ind, id obj) {
    for (Class c = [obj class]; c && c != [NSObject class] && c != [NSResponder class]; c = class_getSuperclass(c)) {
        static NSSet *ok; static dispatch_once_t once; dispatch_once(&once, ^{ ok = [NSSet setWithArray:@[@"itemIdentifier",@"label",@"paletteLabel",@"visibilityPriority",@"minSize",@"maxSize",@"bordered",@"navigational",@"enabled",@"showsIndicator",@"controlRepresentation",@"selectionMode",@"selectedIndex",@"preferredWidthForSearchFieldRepresentation",@"resignsFirstResponderWithCancelButton",@"searchField",@"tag",@"toolTip",@"menuFormRepresentation",@"displayMode",@"sizeMode",@"showsBaselineSeparator",@"allowsUserCustomization",@"centeredItemIdentifiers",@"itemIdentifiers",@"arrowPosition",@"pullsDown",@"bezelStyle",@"controlSize",@"imagePosition",@"showsDisclosureChevron",@"preferredEdge",@"autoenablesItems",@"cellSize",@"isBordered",@"title",@"alignment",@"isTransparent",@"showsBorderOnlyWhileMouseInside",@"bezelColor",@"contentTintColor",@"hasDestructiveAction",@"imageScaling",@"symbolConfiguration",@"style",@"isNavigational",@"isEnabled",@"isBordered",@"isHidden",@"allowsExpansionToolTips",@"alwaysShowsToolbarItemButtonFrame",@"segmentCount",@"segmentStyle",@"trackingMode",@"selectedSegment",@"segmentDistribution",@"placeholderString",@"sendsSearchStringImmediately",@"sendsWholeSearchString",@"centersPlaceholder",@"maximumRecents",@"cancelButtonCell",@"searchButtonCell",@"preferredMaxLayoutWidth",@"intrinsicContentSize",@"fittingSize",@"widthAdjustLimit",@"usesSingleLineMode"]]; });
        unsigned n = 0; objc_property_t *pl = class_copyPropertyList(c, &n);
        for (unsigned i = 0; i < n; i++) {
            NSString *k = @(property_getName(pl[i])); id v = nil;
            if (![ok containsObject:k]) continue;
            @try { v = [obj valueForKey:k]; } @catch (id e) { v = @"<unreadable>"; }
            [s appendFormat:@"%@.%@ = %@\n", ind, k, Short(v)];
        }
        free(pl);
        unsigned m = 0; Ivar *il = class_copyIvarList(c, &m);
        for (unsigned i = 0; i < m; i++) {
            const char *t = ivar_getTypeEncoding(il[i]); NSString *nm = @(ivar_getName(il[i])); NSString *val = nil;
            @try {
                if (t[0] == '@') val = Short(object_getIvar(obj, il[i]));
                else { char *p = (char *)(__bridge void *)obj + ivar_getOffset(il[i]);
                    if (t[0] == 'B' || t[0] == 'c' || t[0] == 'C') val = [NSString stringWithFormat:@"%d", *(unsigned char *)p];
                    else if (t[0] == 'q' || t[0] == 'Q' || t[0] == 'l') val = [NSString stringWithFormat:@"%lld", *(long long *)p];
                    else if (t[0] == 'i' || t[0] == 'I') val = [NSString stringWithFormat:@"%d", *(int *)p];
                    else if (t[0] == 'd') val = [NSString stringWithFormat:@"%g", *(double *)p];
                    else if (t[0] == '{' && strstr(t, "CGSize")) val = [NSString stringWithFormat:@"%g x %g", *(double *)p, *(double *)(p + 8)];
                    else if (t[0] == '{' && strstr(t, "CGRect")) val = [NSString stringWithFormat:@"%g %g %g %g", *(double *)p, *(double *)(p + 8), *(double *)(p + 16), *(double *)(p + 24)]; }
            } @catch (id e) {}
            if (val) [s appendFormat:@"%@  ivar %@ = %@\n", ind, nm, val];
        }
        free(il);
    }
}
static void DumpImage(NSMutableString *s, NSString *ind, NSImage *im) {
    if (!im) return;
    [s appendFormat:@"%@image %@ size %@ template %d\n", ind, Short(im), NSStringFromSize(im.size), im.isTemplate];
    @try { [s appendFormat:@"%@  symbolConfiguration %@\n", ind, Short([im valueForKey:@"symbolConfiguration"])]; } @catch (id e) {}
    for (NSImageRep *r in im.representations) { [s appendFormat:@"%@  rep %@\n", ind, NSStringFromClass([r class])]; Dump(s, [ind stringByAppendingString:@"    "], r); }
}
static void Flush(NSString *t){ static FILE*f; if(!f) f=fopen([NSString stringWithFormat:@"/tmp/tbprobe-%d.log",getpid()].UTF8String,"w"); fputs(t.UTF8String,f); fputs("\n",f); fflush(f); }

typedef struct { double w, h; } PSz; typedef struct { double x, y, w, h; } PRc;
static void CallAll(NSMutableString *s, NSString *ind, id obj) {
    static NSSet *bad; if (!bad) bad = [NSSet setWithArray:@[@"dealloc",@"retain",@"release",@"autorelease",@"copy",@"mutableCopy",@"init",@"new",@"retainCount",@"_tryRetain",@"_isDeallocating",@"finalize",@"hash",@"description",@"debugDescription",@"superclass",@"class",@"zone",@"self",@"isProxy",@"become",@".cxx_destruct"]];
    for (Class c = [obj class]; c && c != [NSObject class]; c = class_getSuperclass(c)) {
        unsigned n = 0; Method *ml = class_copyMethodList(c, &n);
        for (unsigned i = 0; i < n; i++) { SEL sel = method_getName(ml[i]); NSString *nm = NSStringFromSelector(sel); if ([nm containsString:@":"] || [bad containsObject:nm] || [nm hasPrefix:@"."] || [nm hasPrefix:@"set"] || [nm hasPrefix:@"init"] || [nm hasPrefix:@"copy"] || [nm hasPrefix:@"mutableCopy"] || [nm hasPrefix:@"new"] || [nm hasPrefix:@"accessibility"]) continue;
            char rt[64]; method_getReturnType(ml[i], rt, sizeof rt); NSString *v = nil;
            @try {
                if (rt[0] == 'c' || rt[0] == 'B') v = [NSString stringWithFormat:@"%d", ((BOOL (*)(id, SEL))objc_msgSend)(obj, sel)];
                else if (strchr("qQlLiI", rt[0])) v = [NSString stringWithFormat:@"%ld", ((long (*)(id, SEL))objc_msgSend)(obj, sel)];
                else if (rt[0] == 'd') v = [NSString stringWithFormat:@"%g", ((double (*)(id, SEL))objc_msgSend)(obj, sel)];
                else if (!strncmp(rt, "{CGSize", 7)) { PSz z = ((PSz (*)(id, SEL))objc_msgSend)(obj, sel); v = [NSString stringWithFormat:@"%g x %g", z.w, z.h]; }
                else if (!strncmp(rt, "{CGRect", 7)) { PRc r = ((PRc (*)(id, SEL))objc_msgSend_stret)(obj, sel); v = [NSString stringWithFormat:@"%g %g %g %g", r.x, r.y, r.w, r.h]; }
                else if (rt[0] == '@') v = Short(((id (*)(id, SEL))objc_msgSend)(obj, sel));
            } @catch (id e) { v = @"<exception>"; }
            if (v) [s appendFormat:@"%@%s %@ = %@\n", ind, class_getName(c), nm, v];
        }
        free(ml);
    }
}
static void Walk(NSMutableString *s, NSView *v, int d) {
    NSString *ind = [@"" stringByPaddingToLength:d * 2 withString:@" " startingAtIndex:0];
    [s appendFormat:@"%@[%@] frame=%@ hidden=%d\n", ind, NSStringFromClass([v class]), NSStringFromRect(v.frame), v.hidden]; Flush([NSString stringWithFormat:@"view %@",NSStringFromClass([v class])]);
    NSString *cn = NSStringFromClass([v class]);
    if (![cn hasPrefix:@"_Tt"] && ![cn containsString:@"."] && ([v isKindOfClass:[NSControl class]] || [cn containsString:@"Toolbar"] || [cn containsString:@"Search"])) {
        Dump(s, [ind stringByAppendingString:@"  v"], v);
        if ([v isKindOfClass:[NSControl class]]) {
            id cell = [(NSControl *)v cell]; if (cell) { [s appendFormat:@"%@  cell %@\n", ind, NSStringFromClass([cell class])]; Dump(s, [ind stringByAppendingString:@"    c"], cell);
                @try { [s appendFormat:@"%@    _applicableArrowLocation = %ld\n", ind, ((long (*)(id, SEL))objc_msgSend)(cell, NSSelectorFromString(@"_applicableArrowLocation"))]; } @catch (id e) {}
                @try { [s appendFormat:@"%@    _showsDisclosureChevron = %d\n", ind, ((BOOL (*)(id, SEL))objc_msgSend)(cell, NSSelectorFromString(@"_showsDisclosureChevron"))]; } @catch (id e) {}
                if ([cell isKindOfClass:[NSPopUpButtonCell class]]) { @try { id ii = ((id (*)(id, SEL))objc_msgSend)(cell, NSSelectorFromString(@"_indicatorImage")); [s appendFormat:@"%@    _indicatorImage = %@\n", ind, Short(ii)]; DumpImage(s, [ind stringByAppendingString:@"      "], ii);
                    id vp0 = [cell valueForKey:@"_visualProvider"]; [s appendFormat:@"%@    -- provider methods (no arguments) --\n", ind]; CallAll(s, [ind stringByAppendingString:@"      P "], vp0);
                    id vp = [cell valueForKey:@"_visualProvider"]; id vi = ((id (*)(id, SEL))objc_msgSend)(vp, NSSelectorFromString(@"indicatorImage")); [s appendFormat:@"%@    visualProvider %@ indicatorImage = %@\n", ind, NSStringFromClass([vp class]), Short(vi)]; DumpImage(s, [ind stringByAppendingString:@"      "], vi); } @catch (id e) {} }
            }
            if ([v isKindOfClass:[NSSegmentedControl class]]) { NSSegmentedControl *sc = (NSSegmentedControl *)v; for (NSInteger i = 0; i < sc.segmentCount; i++) { [s appendFormat:@"%@  segment %ld label='%@' width=%g enabled=%d\n", ind, (long)i, [sc labelForSegment:i], [sc widthForSegment:i], [sc isEnabledForSegment:i]]; DumpImage(s, [ind stringByAppendingString:@"    "], [sc imageForSegment:i]); } }
            if ([v isKindOfClass:[NSButton class]]) { DumpImage(s, [ind stringByAppendingString:@"  "], [(NSButton *)v image]); }
            if ([v isKindOfClass:[NSPopUpButton class]]) for (NSMenuItem *mi in [(NSPopUpButton *)v itemArray]) { [s appendFormat:@"%@  menuitem '%@' selected=%d\n", ind, mi.title, mi == [(NSPopUpButton *)v selectedItem]]; DumpImage(s, [ind stringByAppendingString:@"    "], mi.image); }
        }
    }
    for (NSView *c in v.subviews) Walk(s, c, d + 1);
}
static void ClassMethods(NSMutableString *s, const char *cn) {
    Class c = NSClassFromString(@(cn)); if (!c) { [s appendFormat:@"class %s: none\n", cn]; return; }
    for (; c && c != [NSObject class]; c = class_getSuperclass(c)) { unsigned n = 0; Method *m = class_copyMethodList(c, &n);
        for (unsigned i = 0; i < n; i++) { NSString *nm = NSStringFromSelector(method_getName(m[i])); if ([nm rangeOfString:@"rrow" options:NSCaseInsensitiveSearch].length || [nm rangeOfString:@"hevron" options:NSCaseInsensitiveSearch].length || [nm rangeOfString:@"ndicator" options:NSCaseInsensitiveSearch].length || [nm rangeOfString:@"isclosure"].length || [nm rangeOfString:@"cellSize"].length) [s appendFormat:@"  %s %@ (%s)\n", class_getName(c), nm, method_getTypeEncoding(m[i])]; } free(m); }
}
static void DoDump(void) {
    NSMutableString *s = [NSMutableString string];
    ClassMethods(s, "NSPopUpButtonAquaduckVisualProvider"); ClassMethods(s, "TToolbarPopUpButtonCell");
    for (NSWindow *w in [NSApp windows]) {
        if (!w.toolbar || !w.visible) continue;
        NSToolbar *tb = w.toolbar;
        [s appendFormat:@"=== window %@ frame %@ toolbar %@\n", NSStringFromClass([w class]), NSStringFromRect(w.frame), NSStringFromClass([tb class])];
        Dump(s, @"toolbar", tb);
        int i = 0;
        for (NSToolbarItem *it in tb.items) {
            Flush([NSString stringWithFormat:@"item %@",it.itemIdentifier]);
            [s appendFormat:@"--- item %d <%@> id=%@ view=%@\n", i++, NSStringFromClass([it class]), it.itemIdentifier, NSStringFromClass([it.view class])];
            Dump(s, @"  item", it);
            DumpImage(s, @"  ", it.image);
            if ([it isKindOfClass:[NSToolbarItemGroup class]]) for (NSToolbarItem *sub in [(NSToolbarItemGroup *)it subitems]) { [s appendFormat:@"  sub <%@> id=%@ label=%@\n", NSStringFromClass([sub class]), sub.itemIdentifier, sub.label]; DumpImage(s, @"    ", sub.image); }
        }
        [s appendString:@"--- views\n"];
        Walk(s, w.contentView.superview, 0);
    }
    [s writeToFile:[NSString stringWithFormat:@"/tmp/tbprobe-%d.txt", getpid()] atomically:YES encoding:NSUTF8StringEncoding error:nil];
}
static dispatch_source_t src;
__attribute__((constructor)) static void init(void) {
    signal(SIGUSR2, SIG_IGN);
    src = dispatch_source_create(DISPATCH_SOURCE_TYPE_SIGNAL, SIGUSR2, 0, dispatch_get_main_queue());
    dispatch_source_set_event_handler(src, ^{ DoDump(); });
    dispatch_resume(src);
}
