// BSD-2-Clause. Solarium tools/menubar-fit (see README.md).
#import <Cocoa/Cocoa.h>
int main(int argc, char **argv) { @autoreleasepool {
	NSFontWeight wts[] = { NSFontWeightLight, NSFontWeightRegular, NSFontWeightMedium, NSFontWeightSemibold, NSFontWeightBold };
	double tw = atof(argv[2]), th = atof(argv[3]);
	for (double pt = 9; pt <= 20; pt += 0.5) for (int wi = 0; wi < 5; wi++) for (int sc = 1; sc <= 3; sc++) {
		NSImage *img = [[NSImage imageWithSystemSymbolName:@(argv[1]) accessibilityDescription:nil] imageWithSymbolConfiguration:[NSImageSymbolConfiguration configurationWithPointSize:pt weight:wts[wi] scale:(NSImageSymbolScale)sc]];
		NSSize s = img.size; if (fabs(ceil(s.width) - tw) < 0.6 && fabs(ceil(s.height) - th) < 0.6) printf("pt %.1f w %d scale %d -> %.2fx%.2f\n", pt, wi, sc, s.width, s.height);
	}
	NSImage *d = [NSImage imageWithSystemSymbolName:@(argv[1]) accessibilityDescription:nil]; printf("default %gx%g\n", d.size.width, d.size.height);
} }
