// CrushMonitor Windows 宿主：WinForms + WebView2 原生窗口，自己起 node 服务，关窗即退出。
// 编译（.NET Framework 4.x 的 csc，C# 5 语法）：
//   csc /target:winexe /platform:x64 /out:CrushMonitor.exe /r:System.dll /r:System.Drawing.dll ^
//       /r:System.Windows.Forms.dll /r:Microsoft.Web.WebView2.Core.dll /r:Microsoft.Web.WebView2.WinForms.dll host-windows.cs
using System;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Net;
using System.Threading.Tasks;
using System.Windows.Forms;
using Microsoft.Web.WebView2.Core;
using Microsoft.Web.WebView2.WinForms;

namespace CrushMonitor
{
    static class Program
    {
        [STAThread]
        static void Main()
        {
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            Application.Run(new MainForm());
        }
    }

    class MainForm : Form
    {
        private const string Port = "3178";
        private const string Url = "http://127.0.0.1:3178/";
        private WebView2 web;
        private Process server;

        public MainForm()
        {
            Text = "好感监控器";
            ClientSize = new Size(1180, 840);
            MinimumSize = new Size(880, 620);
            StartPosition = FormStartPosition.CenterScreen;

            web = new WebView2();
            web.Dock = DockStyle.Fill;
            Controls.Add(web);

            Load += OnLoad;
            FormClosing += OnClosing;
            Application.ApplicationExit += OnAppExit;
        }

        private async void OnLoad(object sender, EventArgs e)
        {
            try
            {
                string dataDir = Path.Combine(
                    Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                    "CrushMonitor");
                Directory.CreateDirectory(dataDir);
                var env = await CoreWebView2Environment.CreateAsync(
                    null, Path.Combine(dataDir, "WebView2"));
                await web.EnsureCoreWebView2Async(env);
            }
            catch (Exception ex)
            {
                MessageBox.Show(
                    "WebView2 初始化失败：" + ex.Message +
                    "\n\n请确认已安装 Microsoft Edge WebView2 Runtime。",
                    "好感监控器");
                return;
            }

            if (!HealthOk())
            {
                StartServer();
                await WaitForServerAsync();
            }
            web.CoreWebView2.Navigate(Url);
        }

        private void OnClosing(object sender, FormClosingEventArgs e)
        {
            StopServer();
        }

        private void OnAppExit(object sender, EventArgs e)
        {
            StopServer();
        }

        private static string BaseDir()
        {
            return AppDomain.CurrentDomain.BaseDirectory;
        }

        private static string ConfigPath()
        {
            return Path.Combine(
                Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData),
                "CrushMonitor", "model.json");
        }

        private static string LogPath()
        {
            return Path.Combine(
                Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData),
                "CrushMonitor", "server.log");
        }

        private static bool HealthOk()
        {
            try
            {
                var req = (HttpWebRequest)WebRequest.Create(
                    "http://127.0.0.1:" + Port + "/api/health");
                req.Timeout = 1500;
                using (var resp = (HttpWebResponse)req.GetResponse())
                {
                    return (int)resp.StatusCode == 200;
                }
            }
            catch
            {
                return false;
            }
        }

        private void StartServer()
        {
            try
            {
                string baseDir = BaseDir();
                string cfg = ConfigPath();
                Directory.CreateDirectory(Path.GetDirectoryName(cfg));

                var psi = new ProcessStartInfo();
                psi.FileName = Path.Combine(baseDir, "node.exe");
                psi.Arguments = "node_modules\\tsx\\dist\\cli.mjs server\\index.ts";
                psi.WorkingDirectory = Path.Combine(baseDir, "app");
                psi.UseShellExecute = false;
                psi.CreateNoWindow = true;
                psi.RedirectStandardOutput = true;
                psi.RedirectStandardError = true;
                psi.EnvironmentVariables["PORT"] = Port;
                psi.EnvironmentVariables["CRUSH_OPEN_BROWSER"] = "0";
                psi.EnvironmentVariables["CRUSH_CONFIG_PATH"] = cfg;

                server = new Process();
                server.StartInfo = psi;
                server.OutputDataReceived += delegate(object s, DataReceivedEventArgs ev)
                {
                    if (ev.Data != null) AppendLog(ev.Data);
                };
                server.ErrorDataReceived += delegate(object s, DataReceivedEventArgs ev)
                {
                    if (ev.Data != null) AppendLog(ev.Data);
                };
                server.Start();
                server.BeginOutputReadLine();
                server.BeginErrorReadLine();
            }
            catch (Exception ex)
            {
                MessageBox.Show("无法启动本地服务：" + ex.Message, "好感监控器");
            }
        }

        private static void AppendLog(string line)
        {
            try
            {
                File.AppendAllText(LogPath(), line + Environment.NewLine);
            }
            catch
            {
            }
        }

        private async Task WaitForServerAsync()
        {
            for (int i = 0; i < 80; i++)
            {
                if (HealthOk()) return;
                await Task.Delay(400);
            }
        }

        private void StopServer()
        {
            try
            {
                if (server != null && !server.HasExited) server.Kill();
            }
            catch
            {
            }
            server = null;
        }
    }
}
