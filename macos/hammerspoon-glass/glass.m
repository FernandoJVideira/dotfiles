// A Lua module for Hammerspoon: real glass behind the rounded cards of one of its windows.
//   require("glass").apply(windowTitle, { {x, y, w, h, radius}, ... }, {r, g, b, a}, dark) -> found
// x and y count from the top left of the window's content. The Lua functions come from Hammerspoon.
#import <AppKit/AppKit.h>
#import <objc/runtime.h>
#include <math.h>
#include <lauxlib.h>

#define MAX_RECTS 8

static const char viewsKey;

// item `i` of the table on top of the stack; anything but a finite number in range is a Lua error
static double item(lua_State *L, int i, double min, double max) {
  lua_rawgeti(L, -1, i);
  int ok = 0;
  double value = lua_tonumberx(L, -1, &ok);
  if (!ok || !isfinite(value) || value < min || value > max) luaL_error(L, "glass: bad number at index %d", i);
  lua_pop(L, 1);
  return value;
}

static int apply(lua_State *L) {
  if (![NSThread isMainThread]) return luaL_error(L, "glass: not on the main thread");
  const char *title = luaL_checkstring(L, 1);
  luaL_argcheck(L, *title, 1, "empty title");
  luaL_checktype(L, 2, LUA_TTABLE);
  luaL_checktype(L, 3, LUA_TTABLE);
  luaL_checktype(L, 4, LUA_TBOOLEAN);
  lua_settop(L, 4);

  // Everything is read before any Objective-C object is made: a Lua error jumps past their release.
  lua_Unsigned count = lua_rawlen(L, 2);
  luaL_argcheck(L, count <= MAX_RECTS, 2, "too many rectangles");
  double rects[MAX_RECTS][5], tint[4];
  for (lua_Unsigned i = 0; i < count; i++) {
    lua_rawgeti(L, 2, i + 1);
    luaL_argcheck(L, lua_istable(L, -1), 2, "a rectangle is a table");
    for (int j = 0; j < 5; j++) rects[i][j] = item(L, j + 1, 0, 100000);
    lua_pop(L, 1);
  }
  lua_pushvalue(L, 3);
  for (int j = 0; j < 4; j++) tint[j] = item(L, j + 1, 0, 1);
  lua_pop(L, 1);
  BOOL dark = lua_toboolean(L, 4);

  // only Hammerspoon's own windows
  NSWindow *window = nil;
  NSString *wanted = @(title);
  for (NSWindow *candidate in NSApp.windows) {
    if ([candidate.title isEqualToString:wanted]) window = candidate;
  }
  NSView *content = window.contentView;
  if (!content.superview) {
    lua_pushboolean(L, 0);
    return 1;
  }

  NSMutableArray<NSView *> *views = objc_getAssociatedObject(window, &viewsKey);
  if (!views) {
    views = [NSMutableArray array];
    objc_setAssociatedObject(window, &viewsKey, views, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
  }
  // macOS 26 and later; looked up by name, since the SDK that builds this may not know it
  Class glass = NSClassFromString(@"NSGlassEffectView");
  NSColor *color = [NSColor colorWithSRGBRed:tint[0] green:tint[1] blue:tint[2] alpha:tint[3]];
  NSAppearance *look = [NSAppearance appearanceNamed:dark ? NSAppearanceNameDarkAqua : NSAppearanceNameAqua];

  while (views.count > count) {
    [views.lastObject removeFromSuperview];
    [views removeLastObject];
  }
  for (NSUInteger i = 0; i < count; i++) {
    if (i == views.count) {
      NSView *view = glass ? [[glass alloc] init] : [[NSVisualEffectView alloc] init];
      if (!glass) {
        NSVisualEffectView *effect = (NSVisualEffectView *)view;
        effect.material = NSVisualEffectMaterialHUDWindow;
        effect.blendingMode = NSVisualEffectBlendingModeBehindWindow;
        effect.state = NSVisualEffectStateActive;
        NSView *fill = [[NSView alloc] init];
        fill.wantsLayer = YES;
        fill.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
        [effect addSubview:fill];
      }
      [content.superview addSubview:view positioned:NSWindowBelow relativeTo:content];
      [views addObject:view];
    }
    NSView *view = views[i];
    double w = rects[i][2], h = rects[i][3], radius = MIN(rects[i][4], MIN(w, h) / 2);
    view.appearance = look;
    view.frame = NSMakeRect(NSMinX(content.frame) + rects[i][0], NSMaxY(content.frame) - rects[i][1] - h, w, h);
    if (glass) {
      [view setValue:@(radius) forKey:@"cornerRadius"];
      [view setValue:color forKey:@"tintColor"];
    } else {
      // a mask, because a layer's corners do not cut the blur
      NSImage *mask = [NSImage imageWithSize:NSMakeSize(w, h) flipped:NO drawingHandler:^BOOL(NSRect bounds) {
        [[NSBezierPath bezierPathWithRoundedRect:bounds xRadius:radius yRadius:radius] fill];
        return YES;
      }];
      ((NSVisualEffectView *)view).maskImage = mask;
      view.subviews.firstObject.frame = view.bounds;
      view.subviews.firstObject.layer.backgroundColor = color.CGColor;
    }
  }
  [window invalidateShadow];
  lua_pushboolean(L, 1);
  return 1;
}

int luaopen_glass(lua_State *L) {
  luaL_checkversion(L);
  lua_createtable(L, 0, 1);
  lua_pushcfunction(L, apply);
  lua_setfield(L, -2, "apply");
  return 1;
}
