// Compiled only in the isolated AppKit test target.
static void stage(NSAlert *alert, NSArray<NSButton *> *boxes, NSButton *loginButton) {
    static int step;
    step++;
    if (boxes.count != 2 || ![boxes.lastObject.title isEqual:@"org.example.Canvas"] ||
        ![boxes.firstObject.title isEqual:@"org.example.Tiles"])
        abort();
    if (step == 1) {
        if (boxes.firstObject.state || boxes.lastObject.state || loginButton.state)
            abort();
        [boxes.firstObject performClick:nil];
        [boxes.lastObject performClick:nil];
        alert.window.appearance = [NSAppearance appearanceNamed:NSAppearanceNameDarkAqua];
        [alert layout];
        NSView *view = alert.window.contentView;
        NSBitmapImageRep *bitmap = [view bitmapImageRepForCachingDisplayInRect:view.bounds];
        [view cacheDisplayInRect:view.bounds toBitmapImageRep:bitmap];
        NSGraphicsContext *context = [NSGraphicsContext graphicsContextWithBitmapImageRep:bitmap];
        [NSGraphicsContext saveGraphicsState];
        NSGraphicsContext.currentContext = context;
        [[NSColor colorWithSRGBRed:0.14 green:0.15 blue:0.16 alpha:1.0] setFill];
        NSRectFillUsingOperation(NSMakeRect(0, 0, bitmap.pixelsWide, bitmap.pixelsHigh),
                                 NSCompositingOperationDestinationOver);
        [NSGraphicsContext restoreGraphicsState];
        [[bitmap representationUsingType:NSBitmapImageFileTypePNG
                              properties:@{}] writeToFile:@"build/panel.png" atomically:YES];
        [loginButton performClick:nil];
    } else if (step == 2) {
        if (!boxes.firstObject.state || !boxes.lastObject.state || !loginButton.state ||
            alert.buttons.count != 3)
            abort();
    } else
        abort();
    NSButton *btn = step == 1 ? alert.buttons.firstObject : alert.buttons.lastObject;
    [btn performSelector:@selector(performClick:)
              withObject:nil
              afterDelay:0.2
                 inModes:@[ NSModalPanelRunLoopMode, NSDefaultRunLoopMode ]];
}
