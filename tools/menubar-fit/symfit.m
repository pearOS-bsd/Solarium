// BSD-2-Clause. Solarium tools/menubar-fit (see README.md).
// symfit NAME X Y W H [MODE]: finds the symbol configuration whose rendering, centred in the rect (screen pixels, top-left origin), over /tmp/bg.png matches /tmp/real.png best
#import <Cocoa/Cocoa.h>
static unsigned char *load(NSString *p, int *w, int *h) { NSBitmapImageRep *r = [NSBitmapImageRep imageRepWithData:[NSData dataWithContentsOfFile:p]]; *w = (int)r.pixelsWide; *h = (int)r.pixelsHigh; unsigned char *b = calloc(*w * *h * 4, 1); CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB(); CGContextRef c = CGBitmapContextCreate(b, *w, *h, 8, *w * 4, cs, kCGImageAlphaPremultipliedLast); CGContextDrawImage(c, CGRectMake(0, 0, *w, *h), r.CGImage); CGContextRelease(c); CGColorSpaceRelease(cs); return b; }
int main(int argc, char **argv) { @autoreleasepool {
	NSString *name = @(argv[1]); int X = atoi(argv[2]), Y = atoi(argv[3]), W = atoi(argv[4]), H = atoi(argv[5]); int M = 4;
	int w, h; unsigned char *bg = load(@"/tmp/bg.png", &w, &h), *re = load(@"/tmp/real.png", &w, &h);
	double best = 1e30; NSString *bs = nil;
	NSFontWeight wts[] = { NSFontWeightLight, NSFontWeightRegular, NSFontWeightMedium, NSFontWeightSemibold, NSFontWeightBold };
	double P0 = atof(getenv("P0")), P1 = atof(getenv("P1")), A0 = atof(getenv("A0")), A1 = atof(getenv("A1")); int MODES = atoi(getenv("MODES")); for (double pt = P0; pt <= P1 + 1e-6; pt += 0.25) for (int wi = 0; wi < 5; wi++) for (int sc = 1; sc <= 3; sc++) for (int mode = 0; mode < MODES; mode++) for (double al = A0; al <= A1 + 1e-6; al += 0.05) for (int dx = -2; dx <= 2; dx++) for (int dy = -2; dy <= 2; dy++) {
		if (mode >= 1 && sc != 2) continue;
		NSImageSymbolConfiguration *cfg = [NSImageSymbolConfiguration configurationWithPointSize:pt weight:wts[wi] scale:(NSImageSymbolScale)sc];
		if (mode == 1) cfg = [cfg configurationByApplyingConfiguration:[NSImageSymbolConfiguration configurationWithHierarchicalColor:NSColor.whiteColor]];
		if (mode >= 2) cfg = [cfg configurationByApplyingConfiguration:[NSImageSymbolConfiguration configurationWithPaletteColors:@[ NSColor.whiteColor, [NSColor colorWithWhite:1 alpha:(mode - 1) * 0.05] ]]];
		NSImage *base = getenv("VAR") ? [NSImage imageWithSystemSymbolName:name variableValue:atof(getenv("VAR")) accessibilityDescription:nil] : [NSImage imageWithSystemSymbolName:name accessibilityDescription:nil]; NSImage *img = [base imageWithSymbolConfiguration:cfg]; if (!img) { printf("no symbol\n"); return 1; }
		int RW = W + 2 * M, RH = H + 2 * M; unsigned char *buf = calloc(RW * RH * 4, 1);
		for (int y = 0; y < RH; y++) memcpy(buf + y * RW * 4, bg + ((Y - M + y) * w + X - M) * 4, RW * 4);
		CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB(); CGContextRef c = CGBitmapContextCreate(buf, RW, RH, 8, RW * 4, cs, kCGImageAlphaPremultipliedLast);
		NSGraphicsContext *g = [NSGraphicsContext graphicsContextWithCGContext:c flipped:NO]; [NSGraphicsContext saveGraphicsState]; [NSGraphicsContext setCurrentContext:g];
		NSSize s = img.size; NSRect r = NSMakeRect(M + (W - s.width) / 2 + dx * 0.5, M + (H - s.height) / 2 + dy * 0.5, s.width, s.height);
		NSImage *tinted = [NSImage imageWithSize:s flipped:NO drawingHandler:^BOOL(NSRect d) { [img drawInRect:d]; [[NSColor whiteColor] set]; NSRectFillUsingOperation(d, NSCompositingOperationSourceAtop); return YES; }];
		[(mode ? img : tinted) drawInRect:r fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:al];
		[NSGraphicsContext restoreGraphicsState]; CGContextRelease(c); CGColorSpaceRelease(cs);
		double e = 0; for (int y = 0; y < RH; y++) for (int x = 0; x < RW; x++) for (int k = 0; k < 3; k++) { int ry = y; double d = (double)buf[(y * RW + x) * 4 + k] - re[((Y - M + ry) * w + X - M + x) * 4 + k]; e += d * d; }
		free(buf);
		if (e < best) { best = e; bs = [NSString stringWithFormat:@"pt %.1f weight %d scale %d mode %d alpha %.2f dx %.1f dy %.1f size %gx%g rms %.2f", pt, wi, sc, mode, al, dx * 0.5, dy * 0.5, s.width, s.height, sqrt(e / (RW * RH * 3))]; }
	}
	printf("%s\n", bs.UTF8String);
} }
