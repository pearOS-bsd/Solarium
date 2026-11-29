// BSD-2-Clause. Solarium tools/layer-dump.
// sbdump: loaded into a running AppKit program; on SIGUSR2 writes its NSStatusItems (autosave name, priority, length, behavior, display identifier, window frame) to /tmp/sbdump-<pid>.txt
#import <Cocoa/Cocoa.h>
#import <objc/message.h>
#include <signal.h>
static void dump(void) {
	NSMutableString *s = [NSMutableString string];
	for (NSWindow *w in [NSApp windows]) {
		if (![NSStringFromClass([w class]) containsString:@"StatusBarWindow"]) continue;
		id item = nil; @try { item = [w valueForKey:@"statusItem"]; } @catch (id e) {}
		if (!item) @try { item = [[w contentView] valueForKey:@"statusItem"]; } @catch (id e) {}
		[s appendFormat:@"window %ld %@ frame %@ title %@\n", (long)w.windowNumber, NSStringFromClass([w class]), NSStringFromRect(w.frame), w.title];
		if (item) {
			int pr = ((int (*)(id, SEL))objc_msgSend)(item, sel_registerName("_priority"));
			[s appendFormat:@"  item %@ autosave %@ priority %d length %g behavior %lu visible %d displayId %@\n", NSStringFromClass([item class]), [(NSStatusItem *)item autosaveName], pr, [(NSStatusItem *)item length], (unsigned long)[(NSStatusItem *)item behavior], [(NSStatusItem *)item isVisible], ((id (*)(id, SEL))objc_msgSend)(item, sel_registerName("_displayIdentifier"))];
		}
	}
	[s writeToFile:[NSString stringWithFormat:@"/tmp/sbdump-%d.txt", getpid()] atomically:YES encoding:NSUTF8StringEncoding error:nil];
}
__attribute__((constructor)) static void init(void) {
	signal(SIGUSR2, SIG_IGN);
	dispatch_source_t src = dispatch_source_create(DISPATCH_SOURCE_TYPE_SIGNAL, SIGUSR2, 0, dispatch_get_main_queue());
	dispatch_source_set_event_handler(src, ^{ dump(); }); dispatch_resume(src); static id keep; keep = src;
}
