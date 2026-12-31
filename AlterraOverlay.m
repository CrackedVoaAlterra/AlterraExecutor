#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import "lua.h"
#import "lualib.h"
#import "lauxlib.h"

@interface AlterraExecutorView : UIView
@property (nonatomic, strong) UITextView *codeEditor;
@property (nonatomic, strong) UITextView *consoleOutput;
@property (nonatomic, strong) UIButton *toggleButton;
@property (nonatomic, strong) UIView *panelView;
@end

static AlterraExecutorView *sharedExecutor = nil;

// Redirects Lua's print() function into the on-screen console
static int custom_lua_print(lua_State *L) {
    int nargs = lua_gettop(L);
    NSMutableString *output = [NSMutableString string];
    for (int i = 1; i <= nargs; i++) {
        const char *str = luaL_tolstring(L, i, NULL);
        if (str) {
            [output appendFormat:@"%s%@", str, (i < nargs ? @"\t" : @"")];
        }
        lua_pop(L, 1);
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        if (sharedExecutor && sharedExecutor.consoleOutput) {
            NSString *existing = sharedExecutor.consoleOutput.text ?: @"";
            sharedExecutor.consoleOutput.text = [existing stringByAppendingFormat:@"%@\n", output];
        }
    });
    return 0;
}

@implementation AlterraExecutorView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [UIColor clearColor];
        
        // Floating Toggle Pill
        self.toggleButton = [UIButton buttonWithType:UIButtonTypeSystem];
        self.toggleButton.frame = CGRectMake(0, 0, 84, 34);
        self.toggleButton.backgroundColor = [UIColor colorWithRed:0.12 green:0.14 blue:0.18 alpha:0.95];
        [self.toggleButton setTitle:@"Alterra" forState:UIControlStateNormal];
        [self.toggleButton setTitleColor:[UIColor systemCyanColor] forState:UIControlStateNormal];
        self.toggleButton.titleLabel.font = [UIFont boldSystemFontOfSize:13];
        self.toggleButton.layer.cornerRadius = 17;
        self.toggleButton.layer.borderWidth = 1.0;
        self.toggleButton.layer.borderColor = [UIColor systemCyanColor].CGColor;
        [self.toggleButton addTarget:self action:@selector(togglePanel) forControlEvents:UIControlEventTouchUpInside];
        
        UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handleDrag:)];
        [self.toggleButton addGestureRecognizer:pan];
        [self addSubview:self.toggleButton];
        
        // Main Executor Panel
        self.panelView = [[UIView alloc] initWithFrame:CGRectMake(0, 40, 310, 290)];
        self.panelView.backgroundColor = [UIColor colorWithRed:0.09 green:0.10 blue:0.13 alpha:0.96];
        self.panelView.layer.cornerRadius = 14;
        self.panelView.layer.borderWidth = 1.0;
        self.panelView.layer.borderColor = [UIColor colorWithWhite:0.25 alpha:1.0].CGColor;
        self.panelView.hidden = YES;
        [self addSubview:self.panelView];
        
        // Lua Script Input Box
        self.codeEditor = [[UITextView alloc] initWithFrame:CGRectMake(12, 12, 286, 130)];
        self.codeEditor.backgroundColor = [UIColor colorWithRed:0.05 green:0.06 blue:0.08 alpha:1.0];
        self.codeEditor.textColor = [UIColor whiteColor];
        self.codeEditor.font = [UIFont fontWithName:@"Menlo" size:12];
        self.codeEditor.layer.cornerRadius = 8;
        self.codeEditor.autocorrectionType = UITextAutocorrectionTypeNo;
        self.codeEditor.autocapitalizationType = UITextAutocapitalizationTypeNone;
        self.codeEditor.text = @"print('Alterra Lua 5.5.1 Loaded!')\nfor i = 1, 3 do\n  print('Tick:', i)\nend";
        [self.panelView addSubview:self.codeEditor];
        
        // Execute Button
        UIButton *execBtn = [UIButton buttonWithType:UIButtonTypeSystem];
        execBtn.frame = CGRectMake(12, 150, 138, 34);
        execBtn.backgroundColor = [UIColor systemCyanColor];
        [execBtn setTitle:@"Execute" forState:UIControlStateNormal];
        [execBtn setTitleColor:[UIColor blackColor] forState:UIControlStateNormal];
        execBtn.titleLabel.font = [UIFont boldSystemFontOfSize:13];
        execBtn.layer.cornerRadius = 8;
        [execBtn addTarget:self action:@selector(executeScript) forControlEvents:UIControlEventTouchUpInside];
        [self.panelView addSubview:execBtn];
        
        // Clear Button
        UIButton *clearBtn = [UIButton buttonWithType:UIButtonTypeSystem];
        clearBtn.frame = CGRectMake(160, 150, 138, 34);
        clearBtn.backgroundColor = [UIColor colorWithWhite:0.2 alpha:1.0];
        [clearBtn setTitle:@"Clear" forState:UIControlStateNormal];
        [clearBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        clearBtn.titleLabel.font = [UIFont boldSystemFontOfSize:13];
        clearBtn.layer.cornerRadius = 8;
        [clearBtn addTarget:self action:@selector(clearAll) forControlEvents:UIControlEventTouchUpInside];
        [self.panelView addSubview:clearBtn];
        
        // Output Console
        self.consoleOutput = [[UITextView alloc] initWithFrame:CGRectMake(12, 192, 286, 86)];
        self.consoleOutput.backgroundColor = [UIColor blackColor];
        self.consoleOutput.textColor = [UIColor systemGreenColor];
        self.consoleOutput.font = [UIFont fontWithName:@"Menlo" size:11];
        self.consoleOutput.layer.cornerRadius = 8;
        self.consoleOutput.editable = NO;
        self.consoleOutput.text = @"[Console Ready]\n";
        [self.panelView addSubview:self.consoleOutput];
    }
    return self;
}

- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *hit = [super hitTest:point withEvent:event];
    return (hit == self) ? nil : hit;
}

- (void)togglePanel {
    self.panelView.hidden = !self.panelView.hidden;
    [self endEditing:YES];
}

- (void)handleDrag:(UIPanGestureRecognizer *)pan {
    CGPoint translation = [pan translationInView:self.superview];
    CGPoint center = self.center;
    center.x += translation.x;
    center.y += translation.y;
    self.center = center;
    [pan setTranslation:CGPointZero inView:self.superview];
}

- (void)clearAll {
    self.codeEditor.text = @"";
    self.consoleOutput.text = @"";
}

- (void)executeScript {
    [self endEditing:YES];
    const char *script = [self.codeEditor.text UTF8String];
    if (!script) return;
    
    lua_State *L = luaL_newstate();
    luaL_openlibs(L);
    
    // Override print() to route output to the GUI console
    lua_pushcfunction(L, custom_lua_print);
    lua_setglobal(L, "print");
    
    if (luaL_dostring(L, script) != LUA_OK) {
        const char *err = lua_tostring(L, -1);
        self.consoleOutput.text = [self.consoleOutput.text stringByAppendingFormat:@"[Error]: %s\n", err];
        lua_pop(L, 1);
    }
    lua_close(L);
}

@end

// Entry point triggered automatically when Alterra.dylib is injected/loaded
__attribute__((constructor))
static void initializeAlterraDylib(void) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        UIWindow *keyWindow = nil;
        for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
            if ([scene isKindOfClass:[UIWindowScene class]]) {
                UIWindowScene *windowScene = (UIWindowScene *)scene;
                for (UIWindow *window in windowScene.windows) {
                    if (window.isKeyWindow) {
                        keyWindow = window;
                        break;
                    }
                }
            }
        }
        if (keyWindow && !sharedExecutor) {
            sharedExecutor = [[AlterraExecutorView alloc] initWithFrame:CGRectMake(20, 60, 310, 340)];
            [keyWindow addSubview:sharedExecutor];
        }
    });
}
