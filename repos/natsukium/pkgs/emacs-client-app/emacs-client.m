// Emacs Client.app: a thin Launch Services front-end for emacsclient.
//
// Upstream emacs-plus compiles this bundle from AppleScript with osacompile,
// but /usr/bin/osacompile is unreachable from the Nix build sandbox, so the
// same three entry points are implemented as a minimal Cocoa application:
// opening files from Finder or drag-and-drop, handling org-protocol:// URLs,
// and a bare launch from the Dock or Spotlight.
//
// EMACS_BINDIR is defined at build time with the bin directory of the Emacs
// this bundle fronts.

#import <AppKit/AppKit.h>

@interface EmacsClientDelegate : NSObject <NSApplicationDelegate>
@end

@implementation EmacsClientDelegate {
  BOOL _handledOpenRequest;
  BOOL _launchSettled;
  NSUInteger _runningClients;
}

- (void)runEmacsclientWithArguments:(NSArray<NSString *> *)arguments {
  NSString *binDirectory = @EMACS_BINDIR;
  NSString *emacsclient = [binDirectory stringByAppendingPathComponent:@"emacsclient"];

  NSTask *task = [[NSTask alloc] init];
  task.executableURL = [NSURL fileURLWithPath:emacsclient];
  task.arguments = arguments;

  // "emacsclient -a ''" starts the daemon with execvp("emacs"), and an app
  // launched from Finder or the Dock only has the system directories on PATH.
  NSMutableDictionary<NSString *, NSString *> *environment =
      [NSProcessInfo.processInfo.environment mutableCopy];
  NSString *path = environment[@"PATH"];
  environment[@"PATH"] =
      path.length ? [binDirectory stringByAppendingFormat:@":%@", path] : binDirectory;
  task.environment = environment;

  // Waiting on the main thread instead would freeze the app with a spinning
  // cursor for as long as a busy daemon leaves emacsclient unanswered.
  task.terminationHandler = ^(NSTask *finished) {
    dispatch_async(dispatch_get_main_queue(), ^{
      self->_runningClients--;
      [self finishIfIdle];
    });
  };

  NSError *error = nil;
  if (![task launchAndReturnError:&error]) {
    NSLog(@"Emacs Client: cannot run %@: %@", emacsclient, error);
    return;
  }
  _runningClients++;
}

- (void)raiseEmacs {
  for (NSRunningApplication *app in NSWorkspace.sharedWorkspace.runningApplications) {
    // Frames served by "emacs --daemon" belong to an unbundled process, so
    // matching on the bundle identifier alone would miss the common case.
    BOOL isEmacs = [app.bundleIdentifier isEqualToString:@"org.gnu.Emacs"] ||
                   [app.localizedName caseInsensitiveCompare:@"Emacs"] == NSOrderedSame;
    if (isEmacs) {
      [app activateWithOptions:NSApplicationActivateAllWindows];
      return;
    }
  }
}

- (void)finishIfIdle {
  if (!_launchSettled || _runningClients > 0) {
    return;
  }
  // Raise only once every emacsclient has exited even though each was given
  // -n: with "-a ''" it may have to start a daemon first, and raising Emacs
  // before the frame exists would activate nothing.
  [self raiseEmacs];
  [NSApp terminate:nil];
}

- (void)application:(NSApplication *)application openURLs:(NSArray<NSURL *> *)urls {
  _handledOpenRequest = YES;

  for (NSURL *url in urls) {
    if (url.isFileURL) {
      [self runEmacsclientWithArguments:@[ @"-c", @"-a", @"", @"-n", url.path ]];
    } else {
      // -r reuses the current frame and creates one only when the daemon has
      // none; with -n alone a frameless daemon would swallow the URL.
      [self runEmacsclientWithArguments:@[ @"-r", @"-a", @"", @"-n", url.absoluteString ]];
    }
  }

  [self finishIfIdle];
}

- (void)applicationDidFinishLaunching:(NSNotification *)notification {
  // Launch Services delivers open requests while the application is finishing
  // its launch, so wait a moment before concluding that this was a bare launch
  // from the Dock or Spotlight.
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.2 * NSEC_PER_SEC)),
                 dispatch_get_main_queue(), ^{
                   self->_launchSettled = YES;
                   if (!self->_handledOpenRequest) {
                     [self runEmacsclientWithArguments:@[ @"-c", @"-a", @"", @"-n" ]];
                   }
                   [self finishIfIdle];
                 });
}

@end

// NSApplication holds its delegate weakly, so keep it alive at file scope.
static EmacsClientDelegate *delegate;

int main(int argc, const char *argv[]) {
  @autoreleasepool {
    NSApplication *application = NSApplication.sharedApplication;
    delegate = [[EmacsClientDelegate alloc] init];
    application.delegate = delegate;
    [application run];
  }
  return 0;
}
