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

        // Single custom PopupBaseMenuItem holding the Inferna card layout
        this._menuItem = new PopupMenu.PopupBaseMenuItem({
            reactive: false,
            can_focus: false,
        });
        this._popupBox = new St.BoxLayout({
            ...VERTICAL_BOX,
            style_class: 'inferna-jpy-popup',
            x_expand: true,
        });
        this._menuItem.add_child(this._popupBox);
        this.menu.addMenuItem(this._menuItem);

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

    _render() {
        const snap = this._snapshot;
        const state = snap?.state ?? 'stopped';
        const mode = snap?.mode ?? null;
        const port = snap?.port ?? 8888;
        const gpuSupported = Boolean(snap?.gpuSupported);
        const kernels = Number(snap?.kernels ?? 0);
        const sessions = Array.isArray(snap?.sessions) ? snap.sessions : [];
        const unit = snap?.unit ?? 'inferna-jupyter.service';

        // 1) Update Top Bar pill
        for (const cls of ['inferna-jpy-idle', 'inferna-jpy-running', 'inferna-jpy-gpu', 'inferna-jpy-starting']) {
            this._barIcon.remove_style_class_name(cls);
            this._barLabel.remove_style_class_name(cls);
        }

        if (this._busyLabel || state === 'starting') {
            this._barIcon.add_style_class_name('inferna-jpy-starting');
            this._barLabel.add_style_class_name('inferna-jpy-starting');
            this._barLabel.text = '...';
            this._barLabel.visible = true;
        } else if (state === 'running') {
            const cls = mode === 'gpu' ? 'inferna-jpy-gpu' : 'inferna-jpy-running';
            this._barIcon.add_style_class_name(cls);
            this._barLabel.add_style_class_name(cls);
            if (mode === 'gpu') {
                this._barLabel.text = kernels > 0 ? `GPU·${kernels}` : 'GPU';
            } else {
                this._barLabel.text = kernels > 0 ? `${kernels}` : 'Lab';
            }
            this._barLabel.visible = true;
        } else {
            this._barIcon.add_style_class_name('inferna-jpy-idle');
            this._barLabel.add_style_class_name('inferna-jpy-idle');
            this._barLabel.visible = false;
        }

        // 2) Rebuild Popup UI
        this._popupBox.destroy_all_children();

        // Header
        const header = new St.BoxLayout({
            style_class: 'inferna-jpy-header',
            x_expand: true,
            y_align: Clutter.ActorAlign.CENTER,
        });

        const titleCol = new St.BoxLayout({
            ...VERTICAL_BOX,
            x_expand: true,
        });
        titleCol.add_child(new St.Label({
            text: 'Inferna JupyterLab',
            style_class: 'inferna-jpy-title',
        }));

        let metaText = `Stopped · :${port}`;
        if (this._busyLabel) {
            metaText = this._busyLabel;
        } else if (state === 'starting') {
            metaText = `Starting (${(mode || 'cpu').toUpperCase()}) · :${port}...`;
        } else if (state === 'running') {
            const parts = [`Running (${(mode || 'cpu').toUpperCase()})`, `:${port}`];
            if (snap?.memoryMb)
                parts.push(`${snap.memoryMb} MB`);
            metaText = parts.join(' · ');
        }
        titleCol.add_child(new St.Label({
            text: metaText,
            style_class: 'inferna-jpy-meta',
        }));

        const badge = new St.Label({
            text: this._busyLabel
                ? 'WAIT'
                : state === 'running'
                    ? (mode === 'gpu' ? 'GPU' : 'ON')
                    : state === 'starting'
                        ? 'BOOT'
                        : 'IDLE',
            style_class: state === 'running'
                ? (mode === 'gpu' ? 'inferna-jpy-badge inferna-jpy-badge-gpu' : 'inferna-jpy-badge inferna-jpy-badge-on')
                : 'inferna-jpy-badge inferna-jpy-badge-idle',
            y_align: Clutter.ActorAlign.CENTER,
        });

        const refreshBtn = new St.Button({
            label: '↻',
            style_class: 'inferna-jpy-icon-btn',
            can_focus: true,
            y_align: Clutter.ActorAlign.CENTER,
        });
        refreshBtn.connect('clicked', () => this._refreshStatus());

        header.add_child(titleCol);
        header.add_child(badge);
        header.add_child(refreshBtn);
        this._popupBox.add_child(header);

        // Main Action Card
        const actionCard = new St.BoxLayout({
            ...VERTICAL_BOX,
            style_class: 'inferna-jpy-card',
            x_expand: true,
        });

        const openBtn = new St.Button({
            label: state === 'running' ? '↗  Open JupyterLab' : '▶  Start & Open JupyterLab',
            style_class: 'inferna-jpy-primary-btn',
            can_focus: true,
            x_expand: true,
        });
        openBtn.connect('clicked', () => {
            this._runAction(['inferna-jupyter-ctl', 'open'], 'Opening JupyterLab...', true);
        });
        actionCard.add_child(openBtn);

        const ctlRow = new St.BoxLayout({
            style_class: 'inferna-jpy-btn-row',
            x_expand: true,
        });

        if (state === 'stopped') {
            const startBtn = new St.Button({
                label: 'Start CPU',
                style_class: 'inferna-jpy-sec-btn',
                can_focus: true,
                x_expand: true,
            });
            startBtn.connect('clicked', () => {
                this._runAction(['inferna-jupyter-ctl', 'start'], 'Starting (CPU)...');
            });
            ctlRow.add_child(startBtn);

            if (gpuSupported) {
                const gpuBtn = new St.Button({
                    label: '⚡ Open GPU',
                    style_class: 'inferna-jpy-gpu-btn',
                    can_focus: true,
                    x_expand: true,
                });
                gpuBtn.connect('clicked', () => {
                    this._runAction(['inferna-jupyter-ctl', 'open', '--gpu'], 'Starting (NVIDIA GPU)...', true);
                });
                ctlRow.add_child(gpuBtn);
            }
        } else {
            const stopBtn = new St.Button({
                label: '■ Stop',
                style_class: 'inferna-jpy-danger-btn',
                can_focus: true,
                x_expand: true,
            });
            stopBtn.connect('clicked', () => {
                this._runAction(['inferna-jupyter-ctl', 'stop'], 'Stopping...');
            });
            ctlRow.add_child(stopBtn);

            const restartBtn = new St.Button({
                label: '↻ Restart',
                style_class: 'inferna-jpy-sec-btn',
                can_focus: true,
                x_expand: true,
            });
            restartBtn.connect('clicked', () => {
                this._runAction(['inferna-jupyter-ctl', 'restart'], 'Restarting...');
            });
            ctlRow.add_child(restartBtn);

            if (gpuSupported) {
                const toGpu = mode !== 'gpu';
                const switchBtn = new St.Button({
                    label: toGpu ? '⚡ GPU' : 'CPU',
                    style_class: toGpu ? 'inferna-jpy-gpu-btn' : 'inferna-jpy-sec-btn',
                    can_focus: true,
                });
                switchBtn.connect('clicked', () => {
                    this._runAction(
                        ['inferna-jupyter-ctl', 'restart', toGpu ? '--gpu' : '--cpu'],
                        toGpu ? 'Switching to GPU...' : 'Switching to CPU...'
                    );
                });
                ctlRow.add_child(switchBtn);
            }
        }

        actionCard.add_child(ctlRow);
        this._popupBox.add_child(actionCard);

        // Editor connection card (VS Code, Cursor, VSCodium, Zed...)
        {
            const edCard = new St.BoxLayout({
                ...VERTICAL_BOX,
                style_class: 'inferna-jpy-card',
                x_expand: true,
            });
            edCard.add_child(new St.Label({
                text: 'Conectar editores',
                style_class: 'inferna-jpy-section-title',
            }));

            const mkBtn = (label, cb) => {
                const b = new St.Button({
                    label,
                    style_class: 'inferna-jpy-sec-btn',
                    can_focus: true,
                    x_expand: true,
                });
                b.connect('clicked', cb);
                return b;
            };

            const copyRow = new St.BoxLayout({style_class: 'inferna-jpy-btn-row', x_expand: true});
            const serverUrl = snap?.serverUrl;
            copyRow.add_child(mkBtn('Copiar URL', () => {
                if (state === 'running' && serverUrl)
                    this._copy(serverUrl, 'URL do servidor (com token)');
                else
                    this._runAction(['inferna-jupyter-ctl', 'start'], 'Iniciando...');
            }));
            copyRow.add_child(mkBtn('Copiar token', () => {
                if (snap?.token)
                    this._copy(snap.token, 'Token');
                else
                    this._runAction(['inferna-jupyter-ctl', 'start'], 'Iniciando...');
            }));
            edCard.add_child(copyRow);

            const edRow = new St.BoxLayout({style_class: 'inferna-jpy-btn-row', x_expand: true});
            for (const [label, name] of [['VS Code', 'code'], ['Cursor', 'cursor'], ['Tarot', 'tarot'], ['Zed', 'zed']]) {
                edRow.add_child(mkBtn(label, () => {
                    this._runAction(['inferna-jupyter-ctl', 'editor', name], `Abrindo ${label}...`, true);
                }));
            }
            edCard.add_child(edRow);

            edCard.add_child(new St.Label({
                text: 'VS Code: Select Kernel → Jupyter Kernel → Inferna JupyterLab.',
                style_class: 'inferna-jpy-note',
            }));
            this._popupBox.add_child(edCard);
        }

        // Active Kernels / Sessions Card (only when running)
        if (state === 'running') {
            const sessCard = new St.BoxLayout({
                ...VERTICAL_BOX,
                style_class: 'inferna-jpy-card',
                x_expand: true,
            });

            const sessHead = new St.BoxLayout({
                style_class: 'inferna-jpy-card-header',
                x_expand: true,
            });
            sessHead.add_child(new St.Label({
                text: 'Active Kernels',
                style_class: 'inferna-jpy-section-title',
                x_expand: true,
            }));
            sessHead.add_child(new St.Label({
                text: `${kernels}`,
                style_class: 'inferna-jpy-count',
            }));
            sessCard.add_child(sessHead);

            if (sessions.length === 0) {
                sessCard.add_child(new St.Label({
                    text: 'No open notebooks yet.',
                    style_class: 'inferna-jpy-note',
                }));
            } else {
                for (const sess of sessions.slice(0, 5)) {
                    const row = new St.BoxLayout({
                        style_class: 'inferna-jpy-session-row',
                        x_expand: true,
                    });
                    row.add_child(new St.Label({
                        text: sess.name || 'notebook',
                        style_class: 'inferna-jpy-session-name',
                        x_expand: true,
                    }));
                    row.add_child(new St.Label({
                        text: sess.kernel || 'python',
                        style_class: 'inferna-jpy-session-kernel',
                    }));
                    sessCard.add_child(row);
                }
                if (sessions.length > 5) {
                    sessCard.add_child(new St.Label({
                        text: `+${sessions.length - 5} more session(s)`,
                        style_class: 'inferna-jpy-note',
                    }));
                }
            }

            this._popupBox.add_child(sessCard);
        }

        // Footer quick actions
        const footer = new St.BoxLayout({
            style_class: 'inferna-jpy-btn-row',
            x_expand: true,
        });

        const dirBtn = new St.Button({
            label: 'Notebooks',
            style_class: 'inferna-jpy-footer-btn',
            can_focus: true,
            x_expand: true,
        });
        dirBtn.connect('clicked', () => {
            this._launchDetached(['inferna-jupyter-ctl', 'open-dir']);
        });

        const tabBtn = new St.Button({
            label: 'Browser Tab',
            style_class: 'inferna-jpy-footer-btn',
            can_focus: true,
            x_expand: true,
        });
        tabBtn.connect('clicked', () => {
            this._runAction(['inferna-jupyter-ctl', 'open', '--tab'], 'Opening tab...', true);
        });

        const logsBtn = new St.Button({
            label: '>_ Logs',
            style_class: 'inferna-jpy-footer-btn',
            can_focus: true,
        });
        logsBtn.connect('clicked', () => {
            this._launchDetached(['ghostty', '-e', 'journalctl', '--user', '-u', unit, '-f']);
        });

        footer.add_child(dirBtn);
        footer.add_child(tabBtn);
        footer.add_child(logsBtn);
        this._popupBox.add_child(footer);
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
