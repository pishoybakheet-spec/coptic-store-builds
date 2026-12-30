using System;
using System.Drawing;
using System.IO;
using System.Windows.Forms;
using Microsoft.Web.WebView2.Core;
using Microsoft.Web.WebView2.WinForms;

namespace CopticHost
{
    // Minimal WebView2 host for an offline MSIX: serves the app files that ship inside
    // the package (ms-appx-web:///app/index.html) so the app never needs a network URL.
    internal static class Program
    {
        [STAThread]
        private static void Main()
        {
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            Application.Run(new MainForm());
        }
    }

    internal sealed class MainForm : Form
    {
        private readonly WebView2 _web = new WebView2();

        public MainForm()
        {
            Text = Environment.GetEnvironmentVariable("COP_HOST_TITLE") ?? "App";
            Width = 1280;
            Height = 800;
            MinimumSize = new Size(800, 600);
            StartPosition = FormStartPosition.CenterScreen;

            _web.Dock = DockStyle.Fill;
            Controls.Add(_web);
            Load += async (_, __) => await InitAsync();
        }

        private async System.Threading.Tasks.Task InitAsync()
        {
            var dataDir = Path.Combine(
                Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                "CopticHost", "WebView2");
            Directory.CreateDirectory(dataDir);

            var env = await CoreWebView2Environment.CreateAsync(null, dataDir);
            await _web.EnsureCoreWebView2Async(env);

            // Let the page keep its own look; block accidental external navigation to keep it offline-first.
            _web.CoreWebView2.Settings.AreDefaultContextMenusEnabled = false;
            _web.CoreWebView2.Settings.IsStatusBarEnabled = false;
            _web.CoreWebView2.NewWindowRequested += (s, e) =>
            {
                e.Handled = true;
                _web.CoreWebView2.Navigate(e.Uri);
            };
            _web.CoreWebView2.DocumentTitleChanged += (s, e) => Text = _web.CoreWebView2.DocumentTitle;

            _web.CoreWebView2.Navigate("ms-appx-web:///app/index.html");
        }
    }
}
