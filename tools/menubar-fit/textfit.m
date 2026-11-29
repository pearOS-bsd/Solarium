// BSD-2-Clause. Solarium tools/menubar-fit (see README.md).
// textfit "TEXT" X Y W H: font weight / size / offset / alpha of the menu bar text over /tmp/bg.png against /tmp/real.png (rect top-left origin)
#import <Cocoa/Cocoa.h>
static unsigned char *load(NSString *p, int *w, int *h) { NSBitmapImageRep *r = [NSBitmapImageRep imageRepWithData:[NSData dataWithContentsOfFile:p]]; *w = (int)r.pixelsWide; *h = (int)r.pixelsHigh; unsigned char *b = calloc(*w * *h * 4, 1); CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB(); CGContextRef c = CGBitmapContextCreate(b, *w, *h, 8, *w * 4, cs, kCGImageAlphaPremultipliedLast); CGContextDrawImage(c, CGRectMake(0, 0, *w, *h), r.CGImage); CGContextRelease(c); CGColorSpaceRelease(cs); return b; }
int main(int argc, char **argv) { @autoreleasepool {
	NSString *t = @(argv[1]); int X = atoi(argv[2]), Y = atoi(argv[3]), W = atoi(argv[4]), H = atoi(argv[5]);
	int w, h; unsigned char *bg = load(@"/tmp/bg.png", &w, &h), *re = load(getenv("REAL") ? @(getenv("REAL")) : @"/tmp/real.png", &w, &h);
	double best = 1e30; NSString *bs = nil;
	NSFontWeight wts[] = { NSFontWeightRegular, NSFontWeightMedium, NSFontWeightSemibold };
	for (int fi = 0; fi < 4; fi++) for (double sz = 12.5; sz <= 14.01; sz += 0.5) for (int wi = 0; wi < 3; wi++) for (double al = 0.8; al <= 1.001; al += 0.05) for (int dx = -6; dx <= 6; dx++) for (int dy = -6; dy <= 6; dy++) {
		NSFont *f = fi == 0 ? [NSFont systemFontOfSize:sz weight:wts[wi]] : fi == 1 ? [NSFont menuBarFontOfSize:sz] : fi == 2 ? [NSFont monospacedDigitSystemFontOfSize:sz weight:wts[wi]] : [NSFont systemFontOfSize:sz weight:wts[wi]];
		if (fi == 1 && wi) continue;
		unsigned char *buf = calloc(W * H * 4, 1);
		for (int y = 0; y < H; y++) memcpy(buf + y * W * 4, bg + ((Y + y) * w + X) * 4, W * 4);
		CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB(); CGContextRef c = CGBitmapContextCreate(buf, W, H, 8, W * 4, cs, kCGImageAlphaPremultipliedLast);
		[NSGraphicsContext saveGraphicsState]; [NSGraphicsContext setCurrentContext:[NSGraphicsContext graphicsContextWithCGContext:c flipped:NO]];
		if (fi == 3) CGContextSetShouldSmoothFonts(c, false);
		[t drawAtPoint:NSMakePoint(dx * 0.5 + 2, dy * 0.5 + 2) withAttributes:@{ NSFontAttributeName: f, NSForegroundColorAttributeName: [NSColor colorWithWhite:1 alpha:al] }];
		[NSGraphicsContext restoreGraphicsState]; CGContextRelease(c); CGColorSpaceRelease(cs);
		double e = 0; for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) for (int k = 0; k < 3; k++) { double d = (double)buf[(y * W + x) * 4 + k] - re[((Y + y) * w + X + x) * 4 + k]; e += d * d; }
		free(buf);
		if (e < best) { best = e; bs = [NSString stringWithFormat:@"font %d size %.1f weight %d alpha %.2f origin %.1f,%.1f rms %.2f", fi, sz, wi, al, dx * 0.5 + 2, dy * 0.5 + 2, sqrt(e / (W * H * 3))]; }
	}
	printf("%s\n", bs.UTF8String);
} }
