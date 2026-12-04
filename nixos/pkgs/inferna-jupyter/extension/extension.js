import Clutter from 'gi://Clutter';
import Gio from 'gi://Gio';
import GLib from 'gi://GLib';
import GObject from 'gi://GObject';
import St from 'gi://St';

import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';
import * as Config from 'resource:///org/gnome/shell/misc/config.js';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import * as PanelMenu from 'resource:///org/gnome/shell/ui/panelMenu.js';
import * as PopupMenu from 'resource:///org/gnome/shell/ui/popupMenu.js';

const SHELL_VERSION = Number.parseInt(Config.PACKAGE_VERSION.split('.')[0], 10);
const VERTICAL_BOX = SHELL_VERSION >= 51
    ? {orientation: Clutter.Orientation.VERTICAL}
    : {vertical: true};

const POLL_RUNNING_SEC = 10;
const POLL_IDLE_SEC = 30;
const POLL_TRANSITION_SEC = 2;

const InfernaJupyterIndicator = GObject.registerClass(
class InfernaJupyterIndicator extends PanelMenu.Button {
    _init(extensionPath) {
        super._init(0.5, 'Inferna JupyterLab', false);

        this._extensionPath = extensionPath;
        this._destroyed = false;
        this._polling = false;
        this._busyLabel = null;
        this._pollTimeoutId = 0;
        this._startupId = 0;
        this._snapshot = null;

        // Top-bar pill: symbolic Jupyter icon + compact state/kernel counter
        this._barBox = new St.BoxLayout({
            style_class: 'inferna-jpy-bar-box',
            y_align: Clutter.ActorAlign.CENTER,
        });

        const iconFile = Gio.File.new_for_path(
            GLib.build_filenamev([extensionPath, 'inferna-jupyter-symbolic.svg'])
        );
        this._barIcon = new St.Icon({
            gicon: new Gio.FileIcon({file: iconFile}),
            style_class: 'inferna-jpy-bar-icon inferna-jpy-idle',
            y_align: Clutter.ActorAlign.CENTER,
        });

        this._barLabel = new St.Label({
            text: '',
            style_class: 'inferna-jpy-bar-label inferna-jpy-idle',
            y_align: Clutter.ActorAlign.CENTER,
            visible: false,
        });

        this._barBox.add_child(this._barIcon);
        this._barBox.add_child(this._barLabel);
        this.add_child(this._barBox);

        // Refresh live status whenever the popup is opened
        this._menuOpenId = this.menu.connect('open-state-changed', (_menu, isOpen) => {
            if (isOpen && !this._destroyed)
                this._refreshStatus();
        });

        this._render();

        this._startupId = GLib.timeout_add_seconds(GLib.PRIORITY_DEFAULT, 2, () => {
            this._startupId = 0;
            this._refreshStatus();
            return GLib.SOURCE_REMOVE;
        });
    }

    _schedulePoll(seconds) {
        if (this._pollTimeoutId) {
            GLib.Source.remove(this._pollTimeoutId);
            this._pollTimeoutId = 0;
        }
        if (this._destroyed)
            return;

        this._pollTimeoutId = GLib.timeout_add_seconds(
            GLib.PRIORITY_DEFAULT,
            seconds,
            () => {
                this._pollTimeoutId = 0;
                this._refreshStatus();
                return GLib.SOURCE_REMOVE;
            }
        );
    }

    _nextPollSeconds() {
        const st = this._snapshot?.state;
        if (this._busyLabel || st === 'starting')
            return POLL_TRANSITION_SEC;
        if (st === 'running')
            return POLL_RUNNING_SEC;
        return POLL_IDLE_SEC;
    }

    _refreshStatus() {
        if (this._polling || this._destroyed)
            return;
        this._polling = true;

        try {
            const proc = Gio.Subprocess.new(
                ['inferna-jupyter-ctl', 'status', '--json'],
                Gio.SubprocessFlags.STDOUT_PIPE | Gio.SubprocessFlags.STDERR_SILENCE
            );
            proc.communicate_utf8_async(null, null, (p, res) => {
                this._polling = false;
                if (this._destroyed)
                    return;
                try {
                    const [ok, stdout] = p.communicate_utf8_finish(res);
                    if (ok && stdout && stdout.trim()) {
                        this._snapshot = JSON.parse(stdout);
                    }
                } catch (_e) {
                    // Keep last snapshot on transient read failure
                }
                this._render();
                this._schedulePoll(this._nextPollSeconds());
            });
        } catch (e) {
            this._polling = false;
            console.error('Inferna JupyterLab: failed to query status', e);
            this._schedulePoll(POLL_IDLE_SEC);
        }
    }

    _runAction(argv, busyLabel, closeMenu = false) {
        if (this._destroyed)
            return;
        if (closeMenu)
            this.menu.close();

        this._busyLabel = busyLabel;
        this._render();

        try {
            const proc = Gio.Subprocess.new(
                argv,
                Gio.SubprocessFlags.STDOUT_SILENCE | Gio.SubprocessFlags.STDERR_SILENCE
            );
            proc.wait_async(null, (p, res) => {
                try {
                    p.wait_finish(res);
                } catch (_e) {
                    // Ignore non-fatal command failure
                }
                if (this._destroyed)
                    return;
                this._busyLabel = null;
                this._refreshStatus();
            });
        } catch (e) {
            this._busyLabel = null;
            console.error(`Inferna JupyterLab: failed to run ${argv.join(' ')}`, e);
            this._render();
        }
    }

    _launchDetached(argv) {
        if (this._destroyed)
            return;
        try {
            this.menu.close();
            Gio.Subprocess.new(argv, Gio.SubprocessFlags.NONE);
        } catch (e) {
            console.error(`Inferna JupyterLab: failed to launch ${argv.join(' ')}`, e);
        }
    }

    _copy(text, what) {
        St.Clipboard.get_default().set_text(St.ClipboardType.CLIPBOARD, text);
        Main.notify('Inferna JupyterLab', `${what} copiado para a área de transferência.`);
        this.menu.close();
    }

    _item(label, cb, {icon = null, sensitive = true} = {}) {
        const item = new PopupMenu.PopupMenuItem(label);
        if (icon) {
            item.insert_child_at_index(new St.Icon({
                icon_name: icon,
                style_class: 'popup-menu-icon',
            }), 1);
        }
        item.setSensitive(sensitive);
        item.connect('activate', cb);
        return item;
    }

    _render() {
        const snap = this._snapshot;
        const state = snap?.state ?? 'stopped';
        const mode = snap?.mode ?? null;
        const port = snap?.port ?? 8888;
        const gpuSupported = Boolean(snap?.gpuSupported);
        const kernels = Number(snap?.kernels ?? 0);
        const sessions = Array.isArray(snap?.sessions) ? snap.sessions : [];
        const unit = snap?.unit ?? 'inferna-jupyter.service';
        const busy = Boolean(this._busyLabel);

        // 1) Top bar pill
        for (const cls of ['inferna-jpy-idle', 'inferna-jpy-running', 'inferna-jpy-gpu', 'inferna-jpy-starting']) {
            this._barIcon.remove_style_class_name(cls);
            this._barLabel.remove_style_class_name(cls);
        }
        if (busy || state === 'starting') {
            this._barIcon.add_style_class_name('inferna-jpy-starting');
            this._barLabel.add_style_class_name('inferna-jpy-starting');
            this._barLabel.text = '...';
            this._barLabel.visible = true;
        } else if (state === 'running') {
            const cls = mode === 'gpu' ? 'inferna-jpy-gpu' : 'inferna-jpy-running';
            this._barIcon.add_style_class_name(cls);
            this._barLabel.add_style_class_name(cls);
            this._barLabel.text = mode === 'gpu'
                ? (kernels > 0 ? `GPU·${kernels}` : 'GPU')
                : (kernels > 0 ? `${kernels}` : 'Lab');
            this._barLabel.visible = true;
        } else {
            this._barIcon.add_style_class_name('inferna-jpy-idle');
            this._barLabel.add_style_class_name('inferna-jpy-idle');
            this._barLabel.visible = false;
        }

        // 2) Native GNOME popup menu (same components as the Ubuntu/GNOME system menus)
        this.menu.removeAll();

        let status = `Parado · :${port}`;
        if (busy) {
            status = this._busyLabel;
        } else if (state === 'starting') {
            status = `Iniciando (${(mode || 'cpu').toUpperCase()}) · :${port}…`;
        } else if (state === 'running') {
            const parts = [`Em execução (${(mode || 'cpu').toUpperCase()})`, `:${port}`];
            if (snap?.memoryMb)
                parts.push(`${snap.memoryMb} MB`);
            status = parts.join(' · ');
        }

        const head = new PopupMenu.PopupMenuSection();
        const title = new PopupMenu.PopupMenuItem('JupyterLab', {reactive: false, can_focus: false});
        title.label.add_style_class_name('inferna-jpy-title');
        title.add_child(new St.Label({
            text: status,
            style_class: 'inferna-jpy-meta',
            x_expand: true,
            x_align: Clutter.ActorAlign.END,
            y_align: Clutter.ActorAlign.CENTER,
        }));
        head.addMenuItem(title);
        this.menu.addMenuItem(head);
        this.menu.addMenuItem(new PopupMenu.PopupSeparatorMenuItem());

        // Primary actions
        this.menu.addMenuItem(this._item(
            state === 'running' ? 'Abrir JupyterLab' : 'Iniciar e abrir JupyterLab',
            () => this._runAction(['inferna-jupyter-ctl', 'open'], 'Abrindo JupyterLab…', true),
            {icon: 'applications-science-symbolic'}));

        if (state === 'stopped') {
            this.menu.addMenuItem(this._item('Iniciar (CPU)',
                () => this._runAction(['inferna-jupyter-ctl', 'start'], 'Iniciando (CPU)…'),
                {icon: 'media-playback-start-symbolic'}));
            if (gpuSupported) {
                this.menu.addMenuItem(this._item('Abrir com GPU NVIDIA',
                    () => this._runAction(['inferna-jupyter-ctl', 'open', '--gpu'], 'Iniciando (GPU)…', true),
                    {icon: 'video-display-symbolic'}));
            }
        } else {
            this.menu.addMenuItem(this._item('Reiniciar',
                () => this._runAction(['inferna-jupyter-ctl', 'restart'], 'Reiniciando…'),
                {icon: 'view-refresh-symbolic'}));
            if (gpuSupported) {
                const toGpu = mode !== 'gpu';
                this.menu.addMenuItem(this._item(
                    toGpu ? 'Mudar para GPU NVIDIA' : 'Mudar para CPU',
                    () => this._runAction(
                        ['inferna-jupyter-ctl', 'restart', toGpu ? '--gpu' : '--cpu'],
                        toGpu ? 'Mudando para GPU…' : 'Mudando para CPU…'),
                    {icon: 'video-display-symbolic'}));
            }
            this.menu.addMenuItem(this._item('Parar',
                () => this._runAction(['inferna-jupyter-ctl', 'stop'], 'Parando…'),
                {icon: 'media-playback-stop-symbolic'}));
        }

        // Sessions
        if (state === 'running') {
            this.menu.addMenuItem(new PopupMenu.PopupSeparatorMenuItem(`Kernels ativos (${kernels})`));
            if (sessions.length === 0) {
                const none = new PopupMenu.PopupMenuItem('Nenhum notebook aberto', {reactive: false, can_focus: false});
                none.label.add_style_class_name('inferna-jpy-meta');
                this.menu.addMenuItem(none);
            } else {
                for (const sess of sessions.slice(0, 5)) {
                    const row = new PopupMenu.PopupMenuItem(sess.name || 'notebook', {reactive: false, can_focus: false});
                    row.add_child(new St.Label({
                        text: sess.kernel || 'python',
                        style_class: 'inferna-jpy-meta',
                        x_expand: true,
                        x_align: Clutter.ActorAlign.END,
                        y_align: Clutter.ActorAlign.CENTER,
                    }));
                    this.menu.addMenuItem(row);
                }
                if (sessions.length > 5) {
                    const more = new PopupMenu.PopupMenuItem(`+${sessions.length - 5} sessão(ões)`, {reactive: false, can_focus: false});
                    more.label.add_style_class_name('inferna-jpy-meta');
                    this.menu.addMenuItem(more);
                }
            }
        }

        // Editors submenu
        this.menu.addMenuItem(new PopupMenu.PopupSeparatorMenuItem());
        const editors = new PopupMenu.PopupSubMenuMenuItem('Abrir em editor', true);
        editors.icon.icon_name = 'accessories-text-editor-symbolic';
        for (const [label, name] of [['VS Code', 'code'], ['Cursor', 'cursor'], ['Tarot IDE', 'tarot'], ['Zed', 'zed']]) {
            editors.menu.addMenuItem(this._item(label,
                () => this._runAction(['inferna-jupyter-ctl', 'editor', name], `Abrindo ${label}…`, true)));
        }
        editors.menu.addMenuItem(new PopupMenu.PopupSeparatorMenuItem());
        editors.menu.addMenuItem(this._item('Copiar URL do servidor', () => {
            if (state === 'running' && snap?.serverUrl)
                this._copy(snap.serverUrl, 'URL do servidor (com token)');
            else
                this._runAction(['inferna-jupyter-ctl', 'start'], 'Iniciando…');
        }));
        editors.menu.addMenuItem(this._item('Copiar token', () => {
            if (snap?.token)
                this._copy(snap.token, 'Token');
            else
                this._runAction(['inferna-jupyter-ctl', 'start'], 'Iniciando…');
        }));
        this.menu.addMenuItem(editors);

        // Footer
        this.menu.addMenuItem(this._item('Pasta de notebooks',
            () => this._launchDetached(['inferna-jupyter-ctl', 'open-dir']),
            {icon: 'folder-symbolic'}));
        this.menu.addMenuItem(this._item('Abrir em aba do navegador',
            () => this._runAction(['inferna-jupyter-ctl', 'open', '--tab'], 'Abrindo aba…', true),
            {icon: 'web-browser-symbolic'}));
        this.menu.addMenuItem(this._item('Ver logs',
            () => this._launchDetached(['ghostty', '-e', 'journalctl', '--user', '-u', unit, '-f']),
            {icon: 'utilities-terminal-symbolic'}));
        this.menu.addMenuItem(this._item('Atualizar status', () => this._refreshStatus(),
            {icon: 'view-refresh-symbolic'}));
    }

    destroy() {
        this._destroyed = true;
        if (this._startupId) {
            GLib.Source.remove(this._startupId);
            this._startupId = 0;
        }
        if (this._pollTimeoutId) {
            GLib.Source.remove(this._pollTimeoutId);
            this._pollTimeoutId = 0;
        }
        if (this._menuOpenId) {
            this.menu.disconnect(this._menuOpenId);
            this._menuOpenId = 0;
        }
        super.destroy();
    }
});

export default class InfernaJupyterExtension extends Extension {
    enable() {
        this._indicator = new InfernaJupyterIndicator(this.path);
        Main.panel.addToStatusArea(this.uuid, this._indicator, 2, 'right');
    }

    disable() {
        if (this._indicator) {
            this._indicator.destroy();
            this._indicator = null;
        }
    }
}
