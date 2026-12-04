// Registers the local Inferna JupyterLab as a server in the Jupyter kernel picker.
// No URL/token pasting: the token is read from the controller's state file and
// the service is started on demand through `inferna-jupyter-ctl`.
const vscode = require('vscode');
const cp = require('child_process');
const fs = require('fs');
const os = require('os');
const path = require('path');

const ID = 'inferna-jupyter';

function ctl(args) {
    return new Promise((resolve, reject) => {
        cp.execFile('inferna-jupyter-ctl', args, {timeout: 60000}, (err, stdout) => {
            if (err) reject(err);
            else resolve(stdout.trim());
        });
    });
}

function readToken() {
    const base = process.env.XDG_STATE_HOME || path.join(os.homedir(), '.local', 'state');
    try {
        return fs.readFileSync(path.join(base, 'inferna-jupyter', 'token'), 'utf8').trim();
    } catch (_e) {
        return '';
    }
}

async function activate(context) {
    const jupyter = vscode.extensions.getExtension('ms-toolsai.jupyter');
    if (!jupyter)
        return;
    const api = await jupyter.activate();
    if (!api || !api.createJupyterServerCollection)
        return;

    const changed = new vscode.EventEmitter();
    const server = () => {
        const url = new URL(`http://127.0.0.1:${process.env.INFERNA_JUPYTER_PORT || 8888}/`);
        return {
            id: 'local',
            label: 'Inferna JupyterLab (local)',
            connectionInformation: {baseUrl: vscode.Uri.parse(url.href), token: readToken()},
        };
    };

    const collection = api.createJupyterServerCollection(ID, 'Inferna JupyterLab', {
        onDidChangeServers: changed.event,
        provideJupyterServers: async () => [server()],
        resolveJupyterServer: async (srv) => {
            // Start the on-demand service (idempotent) and wait until it answers.
            const url = await ctl(['url']);
            const u = new URL(url);
            return {
                ...srv,
                connectionInformation: {
                    baseUrl: vscode.Uri.parse(`${u.protocol}//${u.host}/`),
                    token: u.searchParams.get('token') || readToken(),
                },
            };
        },
    });
    collection.documentation = vscode.Uri.parse('https://jupyter-server.readthedocs.io/');
    context.subscriptions.push(collection, changed);
}

function deactivate() {}

module.exports = {activate, deactivate};
