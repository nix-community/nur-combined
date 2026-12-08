using System;
using System.Reflection;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Hosting;
using Telegram.Controls;
using Telegram.Controls.Chats;
using Telegram.Controls.Messages;
using Telegram.Navigation;
using Windows.ApplicationModel;
using Windows.Foundation;

var dispType = Type.GetType("Uno.UI.Dispatching.NativeDispatcher, Uno.UI.Dispatching")!;
dispType.GetField("HasThreadAccessOverride", BindingFlags.Public | BindingFlags.NonPublic | BindingFlags.Static)!
    .SetValue(null, (Func<bool>)(() => true));

typeof(Package).GetMethod("SetEntryAssembly", BindingFlags.Public | BindingFlags.NonPublic | BindingFlags.Static)
    ?.Invoke(null, new object[] { typeof(BootStrapper).Assembly });

// 1. MessageBubblePanel.Measure/Arrange with an ElementStub between Media and Footer.
var bubblePanel = new MessageBubblePanel();
var msgText = new MessageTextBlock();
var msgMedia = new Border { Width = 120, Height = 40 };
var reactionsStub = new ElementStub();
var msgFooter = new MessageFooter { Width = 40, Height = 16 };
Grid.SetRow(msgText, 2);
Grid.SetRow(msgMedia, 3);
Grid.SetRow(msgFooter, 4);
bubblePanel.Children.Add(msgText);
bubblePanel.Children.Add(msgMedia);
bubblePanel.Children.Add(reactionsStub);
bubblePanel.Children.Add(msgFooter);

bubblePanel.Measure(new Size(300, 300));
bubblePanel.Arrange(new Rect(0, 0, bubblePanel.DesiredSize.Width, bubblePanel.DesiredSize.Height));
if (bubblePanel.DesiredSize.Width < 120 || bubblePanel.DesiredSize.Height < 56)
{
    throw new Exception($"MessageBubblePanel layout unexpected with ElementStub: {bubblePanel.DesiredSize}");
}

// 2. MasterDetailView scrolling-host ExpressionAnimations (no `this.Target`, live Visual carrier).
var mdv = new MasterDetailView();
var mdvType = typeof(MasterDetailView);
var bg = new Border { Width = 300, Height = 48 };
var headerText = new TextBlock { Text = "Appearance" };
var action = new ContentControl();
var backBtn = new BackButton();
ElementCompositionPreview.SetIsTranslationEnabled(action, true);
ElementCompositionPreview.SetIsTranslationEnabled(backBtn, true);
const BindingFlags PrivInst = BindingFlags.NonPublic | BindingFlags.Instance;
mdvType.GetField("DetailHeaderBackground", PrivInst)!.SetValue(mdv, bg);
mdvType.GetField("DetailHeaderPresenter", PrivInst)!.SetValue(mdv, headerText);
mdvType.GetField("DetailAction", PrivInst)!.SetValue(mdv, action);
mdvType.GetField("BackButton", PrivInst)!.SetValue(mdv, backBtn);

var setScrollingHost = mdvType.GetMethod("SetScrollingHost", PrivInst, null, new[] { typeof(bool), typeof(double) }, null)!;
setScrollingHost.Invoke(mdv, new object[] { true, 0.0 });
var bgVisual = ElementCompositionPreview.GetElementVisual(bg);
if (Math.Abs(bgVisual.Opacity) > 0.01f)
{
    throw new Exception($"Expected DetailHeaderBackground Opacity=0 at offset 0, got {bgVisual.Opacity}");
}

setScrollingHost.Invoke(mdv, new object[] { true, 32.0 });
if (Math.Abs(bgVisual.Opacity - 1f) > 0.01f)
{
    throw new Exception($"Expected DetailHeaderBackground Opacity=1 at offset 32, got {bgVisual.Opacity}");
}

// 3. StickyHeader ExpressionAnimations (no `this.Target`).
var sticky = new StickyHeader();
sticky.Follow(new BackButton());
typeof(StickyHeader).GetField("TextPart", PrivInst)!.SetValue(sticky, new TextBlock { Text = "Settings" });
typeof(StickyHeader).GetMethod("UpdateTextCenterPoint", PrivInst)!.Invoke(sticky, null);

// 4. ChatHistoryView anchor management without calling unimplemented ItemsStackPanel.ItemsUpdatingScrollMode.
var history = new ChatHistoryView();
var scroller = new ScrollViewer();
typeof(ChatHistoryView).GetProperty("ScrollingHost", BindingFlags.Public | BindingFlags.NonPublic | BindingFlags.Instance)!
    .SetValue(history, scroller);
var stackPanel = new ItemsStackPanel();
typeof(ChatHistoryView).GetMethod("RegisterItemsStackPanel", BindingFlags.Public | BindingFlags.NonPublic | BindingFlags.Instance)!
    .Invoke(history, new object[] { stackPanel });
if (history.CurrentScrollingMode != ItemsUpdatingScrollMode.KeepLastItemInView || !double.IsNaN(scroller.VerticalAnchorRatio))
{
    throw new Exception($"Expected KeepLastItemInView/NaN after RegisterItemsStackPanel, got {history.CurrentScrollingMode}/{scroller.VerticalAnchorRatio}");
}

typeof(ChatHistoryView).GetMethod("ReleaseAnchor", PrivInst)!.Invoke(history, null);
if (history.CurrentScrollingMode != ItemsUpdatingScrollMode.KeepItemsInView || scroller.VerticalAnchorRatio != 0)
{
    throw new Exception($"Expected KeepItemsInView/0 after ReleaseAnchor, got {history.CurrentScrollingMode}/{scroller.VerticalAnchorRatio}");
}

typeof(ChatHistoryView).GetMethod("InvalidateAnchor", PrivInst)!.Invoke(history, null);
if (history.CurrentScrollingMode != ItemsUpdatingScrollMode.KeepLastItemInView || !double.IsNaN(scroller.VerticalAnchorRatio))
{
    throw new Exception($"Expected KeepLastItemInView/NaN after InvalidateAnchor, got {history.CurrentScrollingMode}/{scroller.VerticalAnchorRatio}");
}

// 5. Custom title bar metrics and system caption button toggle.
Environment.SetEnvironmentVariable("UNIGRAM_SYSTEM_TITLEBAR", null);
if (!WindowContext.UseCustomTitleBar || WindowContext.HasSystemCaptionButtons)
{
    throw new Exception("Expected custom title bar active by default on Linux");
}

var customMetrics = new SystemOverlayMetrics();
if (customMetrics.Height != 40 || customMetrics.RightInset != 138 || !customMetrics.IsVisible)
{
    throw new Exception($"Unexpected custom SystemOverlayMetrics: H={customMetrics.Height}, R={customMetrics.RightInset}, V={customMetrics.IsVisible}");
}

Environment.SetEnvironmentVariable("UNIGRAM_SYSTEM_TITLEBAR", "1");
try
{
    if (WindowContext.UseCustomTitleBar || !WindowContext.HasSystemCaptionButtons)
    {
        throw new Exception("Expected UNIGRAM_SYSTEM_TITLEBAR=1 to restore system title bar");
    }

    var systemMetrics = new SystemOverlayMetrics();
    if (systemMetrics.Height != 0 || systemMetrics.RightInset != 0 || systemMetrics.IsVisible)
    {
        throw new Exception($"Unexpected system SystemOverlayMetrics: H={systemMetrics.Height}, R={systemMetrics.RightInset}, V={systemMetrics.IsVisible}");
    }
}
finally
{
    Environment.SetEnvironmentVariable("UNIGRAM_SYSTEM_TITLEBAR", null);
}
