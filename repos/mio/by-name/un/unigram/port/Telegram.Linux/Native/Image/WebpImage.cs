//
// Copyright (c) Fela Ameghino 2015-2026
//
// Distributed under the GNU General Public License v3.0. (See accompanying
// file LICENSE or copy at https://www.gnu.org/licenses/gpl-3.0.txt)
//

using System;
using System.Runtime.InteropServices;
using SkiaSharp;

namespace Telegram.Native
{
    /// <summary>
    /// Managed WebP probe and first-frame decoder backed by SkiaSharp's built-in libwebp,
    /// backing <see cref="PlaceholderImageHelper.IsWebP"/> and <see cref="PlaceholderImageHelper.DrawWebP"/>
    /// on both Linux and macOS without requiring <c>libunigram-native</c>.
    /// </summary>
    internal static class WebpImage
    {
        public static bool Probe(string fileName, out int pixelWidth, out int pixelHeight)
        {
            pixelWidth = 0;
            pixelHeight = 0;

            if (string.IsNullOrEmpty(fileName))
            {
                return false;
            }

            try
            {
                using var codec = SKCodec.Create(fileName);
                if (codec == null || codec.EncodedFormat != SKEncodedImageFormat.Webp)
                {
                    return false;
                }

                var info = codec.Info;
                if (info.Width <= 0 || info.Height <= 0)
                {
                    return false;
                }

                pixelWidth = info.Width;
                pixelHeight = info.Height;
                return true;
            }
            catch
            {
                return false;
            }
        }

        public static byte[] DecodeToFit(string fileName, int maxWidth, out int pixelWidth, out int pixelHeight)
        {
            pixelWidth = 0;
            pixelHeight = 0;

            if (string.IsNullOrEmpty(fileName))
            {
                return null;
            }

            try
            {
                using var codec = SKCodec.Create(fileName);
                if (codec == null || codec.EncodedFormat != SKEncodedImageFormat.Webp)
                {
                    return null;
                }

                var srcInfo = codec.Info;
                if (srcInfo.Width <= 0 || srcInfo.Height <= 0)
                {
                    return null;
                }

                var width = srcInfo.Width;
                var height = srcInfo.Height;
                if (maxWidth > 0 && (width > maxWidth || height > maxWidth))
                {
                    var ratio = Math.Min((double)maxWidth / width, (double)maxWidth / height);
                    width = Math.Max(1, (int)(width * ratio));
                    height = Math.Max(1, (int)(height * ratio));
                }

                var decodeInfo = new SKImageInfo(srcInfo.Width, srcInfo.Height, SKColorType.Bgra8888, SKAlphaType.Premul);
                using var decoded = new SKBitmap(decodeInfo);
                var status = codec.GetPixels(decodeInfo, decoded.GetPixels());
                if (status != SKCodecResult.Success && status != SKCodecResult.IncompleteInput)
                {
                    return null;
                }

                SKBitmap resized = null;
                try
                {
                    var output = decoded;
                    if (width != srcInfo.Width || height != srcInfo.Height)
                    {
                        var targetInfo = new SKImageInfo(width, height, SKColorType.Bgra8888, SKAlphaType.Premul);
                        resized = decoded.Resize(targetInfo, new SKSamplingOptions(SKFilterMode.Linear, SKMipmapMode.Linear));
                        if (resized == null)
                        {
                            return null;
                        }

                        output = resized;
                    }

                    var byteCount = checked(width * height * 4);
                    var pixels = new byte[byteCount];
                    Marshal.Copy(output.GetPixels(), pixels, 0, byteCount);
                    pixelWidth = width;
                    pixelHeight = height;
                    return pixels;
                }
                finally
                {
                    resized?.Dispose();
                }
            }
            catch
            {
                return null;
            }
        }
    }
}
