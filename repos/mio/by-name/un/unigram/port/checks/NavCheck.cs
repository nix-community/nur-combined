using System;
using System.Reflection;
using Microsoft.UI.Xaml.Hosting;
using Telegram.Navigation;
using Windows.ApplicationModel;

var dispType = Type.GetType("Uno.UI.Dispatching.NativeDispatcher, Uno.UI.Dispatching")!;
dispType.GetField("HasThreadAccessOverride", BindingFlags.Public | BindingFlags.NonPublic | BindingFlags.Static)!
    .SetValue(null, (Func<bool>)(() => true));

typeof(Package).GetMethod("SetEntryAssembly", BindingFlags.Public | BindingFlags.NonPublic | BindingFlags.Static)
    ?.Invoke(null, new object[] { typeof(BootStrapper).Assembly });

var bsType = typeof(BootStrapper);
var bs = (BootStrapper)System.Runtime.CompilerServices.RuntimeHelpers.GetUninitializedObject(bsType.Assembly.GetType("Telegram.App")!);
bsType.GetField("<Current>k__BackingField", BindingFlags.NonPublic | BindingFlags.Static)!.SetValue(null, bs);

var frame = new NavigationFrame();
int releasedCount = 0;
PageTransition? seenTransition = null;
frame.Released += (s, e) => releasedCount++;
frame.TransitionStarting += (s, e) => seenTransition = e.Transition;

if (!frame.Navigate(typeof(TestPageA)))
{
    throw new Exception("First NavigationFrame.Navigate returned false");
}

var first = frame.Content;
if (!frame.Navigate(typeof(TestPageB), null, PageTransition.Default))
{
    throw new Exception("Second NavigationFrame.Navigate returned false");
}

var second = frame.Content;
var secondOpacity = ElementComposition.GetElementVisual(second).Opacity;
if (frame.Children.Count != 1
    || frame.Children[0] != second
    || releasedCount != 1
    || seenTransition != PageTransition.None
    || secondOpacity != 1f
    || first.IsLeaving
    || !first.IsHitTestVisible)
{
    throw new Exception($"NavigationFrame transition did not settle: children={frame.Children.Count}, released={releasedCount}, transition={seenTransition}, secondOpacity={secondOpacity}, first.IsLeaving={first.IsLeaving}, first.IsHitTestVisible={first.IsHitTestVisible}");
}

if (!frame.Navigate(typeof(TestPageA), null, PageTransition.Forward))
{
    throw new Exception("Explicit Forward NavigationFrame.Navigate returned false");
}

var third = frame.Content;
var thirdOpacity = ElementComposition.GetElementVisual(third).Opacity;
if (frame.Children.Count != 1
    || frame.Children[0] != third
    || releasedCount != 2
    || seenTransition != PageTransition.None
    || thirdOpacity != 1f)
{
    throw new Exception($"Explicit Forward transition did not settle: children={frame.Children.Count}, released={releasedCount}, transition={seenTransition}, thirdOpacity={thirdOpacity}");
}

public sealed class TestPageA : NavigationPage { }
public sealed class TestPageB : NavigationPage { }
