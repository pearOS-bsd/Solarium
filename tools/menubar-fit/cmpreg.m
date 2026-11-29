// BSD-2-Clause. Solarium tools/menubar-fit (see README.md).
#import <Cocoa/Cocoa.h>
static unsigned char *load(const char *p, int *w, int *h) { NSBitmapImageRep *r = [NSBitmapImageRep imageRepWithData:[NSData dataWithContentsOfFile:@(p)]]; *w = (int)r.pixelsWide; *h = (int)r.pixelsHigh; unsigned char *b = calloc(*w * *h * 4, 1); CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB(); CGContextRef c = CGBitmapContextCreate(b, *w, *h, 8, *w * 4, cs, kCGImageAlphaPremultipliedLast); CGContextDrawImage(c, CGRectMake(0, 0, *w, *h), r.CGImage); CGContextRelease(c); CGColorSpaceRelease(cs); return b; }
int main(int argc, char **argv) { @autoreleasepool { int w, h; unsigned char *a = load(argv[1], &w, &h), *b = load(argv[2], &w, &h); int X = atoi(argv[3]), Y = atoi(argv[4]), W = atoi(argv[5]), H = atoi(argv[6]); double e = 0; int mx = 0;
	for (int y = Y; y < Y + H; y++) for (int x = X; x < X + W; x++) for (int k = 0; k < 3; k++) { int d = a[(y * w + x) * 4 + k] - b[(y * w + x) * 4 + k]; e += d * d; if (abs(d) > mx) mx = abs(d); }
	printf("rms %.2f max %d\n", sqrt(e / (W * H * 3)), mx); } }
