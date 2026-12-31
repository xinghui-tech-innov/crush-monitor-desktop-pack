// CrushMonitor Linux 宿主：GTK3 + WebKit2GTK 原生窗口，自己起 node 服务，关窗即退出。
// 编译：gcc -O2 -o CrushMonitor host-linux.c $(pkg-config --cflags --libs gtk+-3.0 webkit2gtk-4.1)
#include <gtk/gtk.h>
#include <webkit2/webkit2.h>
#include <arpa/inet.h>
#include <limits.h>
#include <netinet/in.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/wait.h>
#include <unistd.h>

#define PORT 3178
#define APP_URL "http://127.0.0.1:3178/"

static GtkWidget *window;
static GtkWidget *webview;
static pid_t server_pid = -1;
static int tries = 80;

static void stop_server(void)
{
    if (server_pid > 0) {
        kill(server_pid, SIGTERM);
        waitpid(server_pid, NULL, 0);
        server_pid = -1;
    }
}

static int health_ok(void)
{
    int fd = socket(AF_INET, SOCK_STREAM, 0);
    if (fd < 0) return 0;
    struct sockaddr_in addr;
    memset(&addr, 0, sizeof addr);
    addr.sin_family = AF_INET;
    addr.sin_port = htons(PORT);
    addr.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    int ok = connect(fd, (struct sockaddr *)&addr, sizeof addr) == 0;
    close(fd);
    return ok;
}

static void start_server(void)
{
    char exe[PATH_MAX];
    ssize_t n = readlink("/proc/self/exe", exe, sizeof exe - 1);
    if (n <= 0) return;
    exe[n] = '\0';
    char *slash = strrchr(exe, '/');
    if (slash) *slash = '\0';

    char node[PATH_MAX], app[PATH_MAX], cfgdir[PATH_MAX], cfg[PATH_MAX];
    snprintf(node, sizeof node, "%s/node", exe);
    snprintf(app, sizeof app, "%s/app", exe);

    const char *xdg = getenv("XDG_CONFIG_HOME");
    if (xdg && *xdg)
        snprintf(cfgdir, sizeof cfgdir, "%s/CrushMonitor", xdg);
    else
        snprintf(cfgdir, sizeof cfgdir, "%s/.config/CrushMonitor", getenv("HOME"));
    snprintf(cfg, sizeof cfg, "%s/model.json", cfgdir);
    g_mkdir_with_parents(cfgdir, 0700);

    server_pid = fork();
    if (server_pid == 0) {
        if (chdir(app) != 0) _exit(127);
        setenv("PORT", "3178", 1);
        setenv("CRUSH_OPEN_BROWSER", "0", 1);
        setenv("CRUSH_CONFIG_PATH", cfg, 1);
        execl(node, node, "node_modules/tsx/dist/cli.mjs", "server/index.ts", (char *)NULL);
        _exit(127);
    }
}

static gboolean try_load(gpointer data)
{
    (void)data;
    if (health_ok()) {
        webkit_web_view_load_uri(WEBKIT_WEB_VIEW(webview), APP_URL);
        return G_SOURCE_REMOVE;
    }
    if (--tries <= 0) {
        webkit_web_view_load_html(
            WEBKIT_WEB_VIEW(webview),
            "<html><body style='font-family:sans-serif;padding:40px'>"
            "<h2>本地服务启动超时</h2><p>日志：~/.config/CrushMonitor/server.log</p>"
            "</body></html>",
            NULL);
        return G_SOURCE_REMOVE;
    }
    return G_SOURCE_CONTINUE;
}

static void on_signal(int sig)
{
    (void)sig;
    if (window) gtk_widget_destroy(window);
}

int main(int argc, char **argv)
{
    gtk_init(&argc, &argv);

    signal(SIGTERM, on_signal);
    signal(SIGINT, on_signal);

    window = gtk_window_new(GTK_WINDOW_TOPLEVEL);
    gtk_window_set_title(GTK_WINDOW(window), "好感监控器");
    gtk_window_set_default_size(GTK_WINDOW(window), 1180, 840);
    gtk_window_set_position(GTK_WINDOW(window), GTK_WIN_POS_CENTER);
    g_signal_connect(window, "destroy", G_CALLBACK(gtk_main_quit), NULL);

    webview = webkit_web_view_new();
    gtk_container_add(GTK_CONTAINER(window), webview);
    gtk_widget_show_all(window);

    if (health_ok()) {
        webkit_web_view_load_uri(WEBKIT_WEB_VIEW(webview), APP_URL);
    } else {
        start_server();
        g_timeout_add(400, try_load, NULL);
    }

    gtk_main();
    stop_server();
    return 0;
}
