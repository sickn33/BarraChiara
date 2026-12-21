#import <AppKit/AppKit.h>
int main() {
    @autoreleasepool {
        NSImage *image = [[NSImage alloc] initWithContentsOfFile:@"brand/icon.png"];
        if (!image)
            return 1;
        for (int n = 16; n <= 512; n *= 2)
            for (int scale = 1; scale <= 2; scale++) {
                int w = n * scale;
                NSBitmapImageRep *rep =
                    [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL
                                                            pixelsWide:w
                                                            pixelsHigh:w
                                                         bitsPerSample:8
                                                       samplesPerPixel:4
                                                              hasAlpha:YES
                                                              isPlanar:NO
                                                        colorSpaceName:NSDeviceRGBColorSpace
                                                           bytesPerRow:0
                                                          bitsPerPixel:0];
                NSGraphicsContext.currentContext = [NSGraphicsContext graphicsContextWithBitmapImageRep:rep];
                [NSGraphicsContext saveGraphicsState];
                NSGraphicsContext.currentContext.imageInterpolation = NSImageInterpolationHigh;
                [image drawInRect:NSMakeRect(0, 0, w, w)];
                [NSGraphicsContext restoreGraphicsState];
                NSString *p = [NSString stringWithFormat:@"build/BarraChiara.iconset/icon_%dx%d%@.png", n, n,
                                                         scale == 2 ? @"@2x" : @""];
                if (![[rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:p
                                                                                             atomically:YES])
                    return 1;
            }
        return 0;
    }
}
