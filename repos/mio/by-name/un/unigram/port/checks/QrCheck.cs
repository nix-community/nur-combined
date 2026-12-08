using System;
using System.IO;
using SkiaSharp;
using Telegram.Controls;
using Telegram.Native;

// 1. Exercise QrCode.CreateGeometry through the built assembly, render the resulting Skia paths
// onto a dark background with the 16px white quiet zone and 48px center logo, and verify finder
// geometry (then zxing-cpp decodes the output PNG).
var token = "tg://login?token=AQHgeRdrov3g3jwHe8T7vwKQCUCEmfKiw9FxPIInbRh22w";
var geo = QrCode.CreateGeometry(token);

using var bmp = new SKBitmap(400, 400);
using (var canvas = new SKCanvas(bmp))
{
    canvas.Clear(new SKColor(0x19, 0x19, 0x19));
    using var white = new SKPaint { Color = SKColors.White, IsAntialias = true };
    canvas.DrawRoundRect(new SKRoundRect(SKRect.Create(73, 73, 254, 254), 16, 16), white);

    canvas.Save();
    canvas.Translate(89, 89);
    using var black = new SKPaint { Color = SKColors.Black, IsAntialias = true };
    canvas.DrawPath(geo.Position.Path, black);
    canvas.DrawPath(geo.Data.Path, black);
    canvas.Restore();

    using var logo = new SKPaint { Color = new SKColor(0x2A, 0xAB, 0xEE), IsAntialias = true };
    canvas.DrawCircle(200, 200, 24, logo);
}

int y = 89 + 21;
int[] expected = { 6, 6, 18, 6, 6, 6 };
int x = 89;
for (int i = 0; i < expected.Length; i++)
{
    bool wantDark = (i % 2 == 0);
    int run = 0;
    while (x < 400 && (bmp.GetPixel(x, y).Red < 128) == wantDark)
    {
        run++;
        x++;
    }

    if (run != expected[i])
    {
        throw new Exception($"Finder run {i} mismatch: got {run}, expected {expected[i]}");
    }
}

using var img = SKImage.FromBitmap(bmp);
using var data = img.Encode(SKEncodedImageFormat.Png, 100);
using (var fs = File.OpenWrite(args[0]))
{
    data.SaveTo(fs);
}

// 2. Exercise SkiaSharp-backed WebP probing and decoding through PlaceholderImageHelper.
var webpPath = Path.Combine(Path.GetDirectoryName(args[0])!, "sample.webp");
using (var webpData = img.Encode(SKEncodedImageFormat.Webp, 90))
using (var fs = File.OpenWrite(webpPath))
{
    webpData.SaveTo(fs);
}

if (!PlaceholderImageHelper.IsWebP(webpPath, out int w, out int h) || w != 400 || h != 400)
{
    throw new Exception($"PlaceholderImageHelper.IsWebP failed: w={w}, h={h}");
}

var buf = PlaceholderImageHelper.DrawWebP(webpPath, 128, out int dw, out int dh);
if (buf == null || dw != 128 || dh != 128 || buf.Length != 128 * 128 * 4)
{
    throw new Exception($"PlaceholderImageHelper.DrawWebP failed: buf={buf?.Length}, dw={dw}, dh={dh}");
}
