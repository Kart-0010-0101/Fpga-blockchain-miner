# server_live.py
from flask import Flask, request, jsonify, render_template_string
from collections import deque
from datetime import datetime
import time

app = Flask(__name__)
LAST_N = 200
results = deque(maxlen=LAST_N)

WINDOW_S = 10
found_timestamps = deque()

@app.route('/found', methods=['POST'])
def found():
    data = request.get_json(force=True)
    nonce = data.get('nonce')
    hashv = data.get('hash')
    ts = time.time()
    rec = {'ts': ts, 'nonce': nonce, 'hash': hashv}
    results.appendleft(rec)
    found_timestamps.appendleft(ts)
    # prune older than WINDOW_S
    cutoff = ts - WINDOW_S
    while found_timestamps and found_timestamps[-1] < cutoff:
        found_timestamps.pop()
    print(f"RECV FOUND: nonce={nonce} hash={hashv[:12]}... ts={ts}")
    return jsonify(success=True), 200

@app.route('/json')
def json_results():
    # return JSON-friendly records
    out = []
    for r in list(results):
        out.append({
            'time': r['ts'],
            'time_str': datetime.fromtimestamp(r['ts']).strftime('%Y-%m-%d %H:%M:%S'),
            'nonce': r['nonce'],
            'hash': r['hash']
        })
    return jsonify(results=out)

@app.route('/')
def index():
    html = """
    <!doctype html>
    <html>
    <head>
      <meta charset="utf-8" />
      <meta name="viewport" content="width=device-width,initial-scale=1" />
      <title>Miner Dashboard — Live</title>
      <style>
        :root{
          --bg:#0f1720; --card:#0b1220; --muted:#9aa6b2; --accent:#57c7ff; --accent-2:#7ef0c7;
          --glass: rgba(255,255,255,0.03);
        }
        html,body{height:100%;margin:0;font-family:Inter,ui-sans-serif,system-ui,Segoe UI,Roboto,'Helvetica Neue',Arial;}
        body{background:linear-gradient(180deg,#071021 0%, #071a23 60%); color:#e6eef6; padding:18px; box-sizing:border-box;}
        .wrap{max-width:1200px;margin:0 auto;}
        header{display:flex;gap:12px;align-items:center;justify-content:space-between;margin-bottom:14px}
        h1{margin:0;font-size:20px;letter-spacing:-0.2px}
        .controls{display:flex;gap:8px;align-items:center}
        .badge{background:var(--glass);padding:8px 10px;border-radius:10px;font-weight:600;color:var(--accent);font-size:13px}
        .muted{color:var(--muted);font-size:13px}
        .search{padding:8px 10px;border-radius:10px;border:1px solid rgba(255,255,255,0.04);background:transparent;color:inherit}
        button{background:var(--accent);border:none;padding:8px 10px;border-radius:8px;color:#012;cursor:pointer;font-weight:700}
        button.ghost{background:transparent;border:1px solid rgba(255,255,255,0.06);color:var(--muted);font-weight:600}
        main{display:grid;grid-template-columns:1fr 320px;gap:18px}
        .card{background:linear-gradient(180deg, rgba(255,255,255,0.02), rgba(255,255,255,0.01));border-radius:12px;padding:12px;border:1px solid rgba(255,255,255,0.02);}
        table{width:100%;border-collapse:collapse;font-size:13px}
        th,td{padding:8px 10px;text-align:left;vertical-align:middle}
        thead th{font-size:12px;color:var(--muted);font-weight:700;border-bottom:1px solid rgba(255,255,255,0.03)}
        tbody tr{border-bottom:1px solid rgba(255,255,255,0.02)}
        .mono{font-family:monospace;font-size:12px;color:#dff}
        .small{font-size:12px;color:var(--muted)}
        .recent { box-shadow: 0 6px 18px rgba(0,0,0,0.45); transform: translateY(-2px); border-left:4px solid var(--accent-2); }
        .right { text-align:right;}
        .control-row{display:flex;gap:8px;align-items:center;justify-content:flex-end;margin-bottom:10px}
        .actions{display:flex;gap:8px;flex-wrap:wrap}
        .stat{display:block;margin-bottom:8px}
        .stat .num{font-size:20px;font-weight:800;color:var(--accent-2)}
        .footer{margin-top:10px;color:var(--muted);font-size:13px}
        @media (max-width:900px){
          main{grid-template-columns:1fr; }
          .controls{flex-direction:column;align-items:flex-start}
        }
      </style>
    </head>
    <body>
      <div class="wrap">
        <header>
          <div>
            <h1>Miner Dashboard — Live</h1>
            <div class="muted">Device: Tang Nano 9K • Server: <span id="serverAddr"></span></div>
          </div>
          <div class="controls">
            <div class="badge" id="liveStatus">Connecting…</div>
            <input id="filter" class="search" placeholder="Search nonce or hash" />
            <div style="width:8px"></div>
            <button id="exportCsv" class="ghost">Export CSV</button>
            <button id="clearBtn" class="ghost">Clear</button>
          </div>
        </header>

        <main>
          <section>
            <div class="card">
              <div class="control-row">
                <div class="muted stat">Total: <span id="totalCount">0</span></div>
                <div class="muted stat">Recent (60s): <span class="num" id="recentRate">0</span> / min</div>
                <div class="muted stat">Unique nonces: <span id="uniqueCount">0</span></div>
                <div style="flex:1"></div>
                <div class="actions small">
                  <label class="small muted">Auto-scroll <input type="checkbox" id="autoScroll" checked /></label>
                </div>
              </div>

              <table id="tbl">
                <thead><tr><th style="width:170px">Time</th><th style="width:120px">Nonce / ID</th><th>Hash</th><th style="width:120px" class="right">Actions</th></tr></thead>
                <tbody></tbody>
              </table>

              <div class="footer">Live updates every 1s. New rows highlight briefly.</div>
            </div>
          </section>

          <aside>
            <div class="card" id="rightCard">
              <h3 style="margin:0 0 10px 0">Details</h3>
              <div class="small muted">Latest activity</div>
              <div style="margin-top:12px">
                <div class="small">Last update: <span id="lastUpdate">—</span></div>
                <div style="height:12px"></div>
                <div class="small">Last nonce:</div>
                <div class="mono" id="lastNonce">—</div>
                <div style="height:8px"></div>
                <div class="small">Last hash (start):</div>
                <div class="mono" id="lastHash">—</div>
              </div>

              <hr style="margin:12px 0;border:none;border-top:1px solid rgba(255,255,255,0.03)" />
              <div class="small muted">Controls</div>
              <div style="margin-top:8px;display:flex;gap:8px">
                <button id="pauseBtn" class="ghost">Pause</button>
                <button id="downloadJson" class="ghost">Save JSON</button>
              </div>

              <div style="height:12px"></div>
              <div class="small muted">Filter tips</div>
              <ul class="small muted">
                <li>Search nonce or any hex substring</li>
                <li>Click ⤓ CSV to export table</li>
              </ul>
            </div>
          </aside>
        </main>
      </div>

      <script>
      // Config
      const JSON_URL = '/json';
      const POLL_MS = 1000;

      // State
      let paused = false;
      let seen = new Map(); // nonce -> count
      let lastResults = [];
      let lastPoll = 0;

      // DOM
      const tbody = document.querySelector('#tbl tbody');
      const liveStatus = document.getElementById('liveStatus');
      const totalCount = document.getElementById('totalCount');
      const recentRate = document.getElementById('recentRate');
      const uniqueCount = document.getElementById('uniqueCount');
      const lastUpdate = document.getElementById('lastUpdate');
      const lastNonce = document.getElementById('lastNonce');
      const lastHash = document.getElementById('lastHash');
      const filterInput = document.getElementById('filter');
      const autoScroll = document.getElementById('autoScroll');
      const pauseBtn = document.getElementById('pauseBtn');

      function formatTime(ts) {
        const d = new Date(ts * 1000);
        return d.toLocaleString();
      }

      function render(results) {
        // results expected: [{time, time_str, nonce, hash}, ...] with newest first
        lastResults = results;
        // compute counts
        const now = Date.now()/1000;
        const recentWindow = 60;
        let recentCount = 0;
        const uniqueSet = new Set();
        for (const r of results) {
          const t = r.time || (Date.parse(r.time_str)/1000);
          if ((now - t) <= recentWindow) recentCount++;
          uniqueSet.add(r.nonce);
        }
        totalCount.textContent = results.length;
        recentRate.textContent = Math.round((recentCount / recentWindow) * 60);
        uniqueCount.textContent = uniqueSet.size;

        lastUpdate.textContent = new Date().toLocaleTimeString();
        if (results.length > 0) {
          lastNonce.textContent = results[0].nonce;
          lastHash.textContent = (results[0].hash || '').slice(0,64);
        }

        // filter string
        const q = (filterInput.value || '').trim().toLowerCase();

        // build rows
        tbody.innerHTML = '';
        for (let i=0;i<results.length;i++){
          const r = results[i];
          if (q) {
            const hay = (r.nonce + ' ' + r.hash + ' ' + r.time_str).toLowerCase();
            if (!hay.includes(q)) continue;
          }
          const tr = document.createElement('tr');
          // highlight new: based on time delta to lastPoll
          const delta = (Date.now()/1000) - (r.time || (Date.parse(r.time_str)/1000));
          if (delta < 2.0) tr.classList.add('recent');

          const tdTime = document.createElement('td');
          tdTime.textContent = r.time_str || formatTime(r.time);
          const tdNonce = document.createElement('td');
          tdNonce.textContent = r.nonce;
          tdNonce.className = 'mono';
          const tdHash = document.createElement('td');
          tdHash.textContent = r.hash;
          tdHash.className = 'mono';

          const tdAct = document.createElement('td');
          tdAct.className = 'right';
          tdAct.innerHTML = `
            <button class="ghost" data-copy="${r.nonce}">Copy</button>
            <button class="ghost" data-copyhash="${r.hash}">CopyHash</button>
          `;

          tr.appendChild(tdTime);
          tr.appendChild(tdNonce);
          tr.appendChild(tdHash);
          tr.appendChild(tdAct);
          tbody.appendChild(tr);
        }

        // attach copy handlers
        tbody.querySelectorAll('button[data-copy]').forEach(b=>{
          b.onclick = e => { navigator.clipboard.writeText(b.getAttribute('data-copy')); b.textContent='Copied'; setTimeout(()=>b.textContent='Copy',700); }
        });
        tbody.querySelectorAll('button[data-copyhash]').forEach(b=>{
          b.onclick = e => { navigator.clipboard.writeText(b.getAttribute('data-copyhash')); b.textContent='Copied'; setTimeout(()=>b.textContent='CopyHash',700); }
        });

        // autoscroll
        if (autoScroll.checked) window.scrollTo({top:0,behavior:'smooth'});
      }

      async function pollOnce(){
        if (paused) { liveStatus.textContent = 'Paused'; return; }
        try {
          const res = await fetch(JSON_URL, {cache:'no-store'});
          if (!res.ok) throw new Error('status '+res.status);
          const j = await res.json();
          const results = j.results || [];
          // results already newest-first in our server
          render(results);
          liveStatus.textContent = 'Live';
          liveStatus.style.color = '';
          lastPoll = Date.now();
        } catch(err) {
          liveStatus.textContent = 'Disconnected';
          liveStatus.style.color = '#ffb86b';
          console.error('poll error',err);
        }
      }

      // polling loop
      let pollTimer = setInterval(pollOnce, POLL_MS);
      pollOnce();

      // UI actions
      document.getElementById('exportCsv').onclick = ()=> {
        const rows = lastResults.slice().reverse(); // oldest-first
        const cols = ['time','nonce','hash'];
        const csv = [cols.join(',')].concat(rows.map(r=>`${JSON.stringify(r.time_str||r.time)},${JSON.stringify(r.nonce)},${JSON.stringify(r.hash)}`)).join('\\n');
        const blob = new Blob([csv],{type:'text/csv'});
        const url = URL.createObjectURL(blob);
        const a = document.createElement('a');
        a.href = url; a.download = 'miner_results.csv'; document.body.appendChild(a); a.click(); a.remove();
      };

      document.getElementById('downloadJson').onclick = ()=>{
        const blob = new Blob([JSON.stringify(lastResults,null,2)],{type:'application/json'});
        const url = URL.createObjectURL(blob);
        const a = document.createElement('a'); a.href=url; a.download='miner_results.json'; document.body.appendChild(a); a.click(); a.remove();
      };

      document.getElementById('clearBtn').onclick = ()=>{
        if (!confirm('Clear results from the UI? (server data remains)')) return;
        tbody.innerHTML=''; lastResults=[]; totalCount.textContent='0'; uniqueCount.textContent='0';
      };

      pauseBtn.onclick = ()=>{
        paused = !paused; pauseBtn.textContent = paused ? 'Resume' : 'Pause';
        if (!paused) pollOnce();
      };

      filterInput.oninput = ()=> pollOnce();

      // server address display
      document.getElementById('serverAddr').textContent = location.host;

      // initial focus
      filterInput.focus();
      </script>
    </body>
    </html>
    """
    return render_template_string(html)


if __name__ == '__main__':
    print("Starting server on 0.0.0.0:5000")
    app.run(host='0.0.0.0', port=5000, debug=False)
