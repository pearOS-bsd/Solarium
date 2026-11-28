// BSD-2-Clause. variant-probe: the glassBackground parameters AppKit gives an NSGlassEffectView of a size, for one private variant and
// optionally one more private property, under an appearance.  Used to find which system variant the real Control Center uses.
//   clang -fobjc-arc -o variant-probe variant-probe.m -framework Cocoa -framework QuartzCore
//   ./variant-probe W H RADIUS [property value]      (variant 9; APP=NSAppearanceNameDarkAqua for an appearance)
#import <Cocoa/Cocoa.h>
#import <QuartzCore/QuartzCore.h>
static id findGlass(CALayer *l) {
  for (id f in l.filters) if ([[f valueForKey:@"type"] isEqual:@"glassBackground"] || [[f description] containsString:@"glassBackground"]) return f;
  for (CALayer *c in l.sublayers) { id r = findGlass(c); if (r) return r; } return nil;
}
int main(int argc, char **argv) { @autoreleasepool {
  [NSApplication sharedApplication]; [NSApp setActivationPolicy:1];
  double W = argc > 1 ? atof(argv[1]) : 304, H = argc > 2 ? atof(argv[2]) : 496, R = argc > 3 ? atof(argv[3]) : 31.5;
  NSWindow *w = [[NSWindow alloc] initWithContentRect:NSMakeRect(100,100,W+40,H+40) styleMask:0 backing:2 defer:NO];
  w.opaque = NO; w.backgroundColor = NSColor.clearColor; w.level = 22; if (getenv("APP")) w.appearance = [NSAppearance appearanceNamed:@(getenv("APP"))];
  NSView *root = [[NSView alloc] initWithFrame:NSMakeRect(0,0,W+40,H+40)]; root.wantsLayer = YES; w.contentView = root; [w orderFrontRegardless];
  NSString *pp = argc > 4 ? @(argv[4]) : @""; long pv = argc > 5 ? atol(argv[5]) : 0; { long v = 9;
    NSView *g = [[NSClassFromString(@"NSGlassEffectView") alloc] initWithFrame:NSMakeRect(20,20,W,H)];
    [g setValue:@(R) forKey:@"cornerRadius"];
    @try { [g setValue:@(v) forKey:@"_variant"]; } @catch (id e) { return 1; }
    if ([pp length]) @try { [g setValue:@(pv) forKey:pp]; } @catch (id e) { return 1; }
    [root addSubview:g];
    [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.25]];
    id f = findGlass(g.layer);
    if (f) printf("%s=%ld innerAmt=%g innerH=%g outerAmt=%g outerH=%g white=%g black=%g sat=%g bleed=%g shadowAmt=%g shadowH=%g blur=%g reflOp=%g\n", pp.UTF8String, pv,
      [[f valueForKey:@"inputInnerRefractionAmount"] doubleValue], [[f valueForKey:@"inputInnerRefractionHeight"] doubleValue], [[f valueForKey:@"inputOuterRefractionAmount"] doubleValue], [[f valueForKey:@"inputOuterRefractionHeight"] doubleValue],
      [[f valueForKey:@"inputFaceColorMatrixWhite"] doubleValue], [[f valueForKey:@"inputFaceColorMatrixBlack"] doubleValue], [[f valueForKey:@"inputFaceColorMatrixSaturation"] doubleValue], [[f valueForKey:@"inputBleedAmount"] doubleValue],
      [[f valueForKey:@"inputShadowAmount"] doubleValue], [[f valueForKey:@"inputShadowHeight"] doubleValue], [[f valueForKey:@"inputBlurRadius"] doubleValue], [[f valueForKey:@"inputRefractionOpacity"] doubleValue]);
    else printf("v%ld no glassBackground\n", v);
    [g removeFromSuperview];
  }
}}
