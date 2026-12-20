// Run with node test/customer_web.cjs. Set CHROME_PATH outside Windows.
const { readFileSync, mkdtempSync, rmSync } = require('node:fs');
const { join } = require('node:path');
const { tmpdir } = require('node:os');
const { createServer } = require('node:http');
const { promisify } = require('node:util');
const execFile = promisify(require('node:child_process').execFile);
const chrome = process.env.CHROME_PATH || 'C:/Program Files/Google/Chrome/Application/chrome.exe';
const asset = name => readFileSync(join(__dirname, '../web/public', name), 'utf8');

async function check() {
  const byId = id => document.getElementById(id);
  const expect = (ok, msg) => { if (!ok) throw Error(msg); };
  const screen = id => {
    expect(byId('screen-' + id).classList.contains('active'), id);
    expect(document.documentElement.scrollWidth <= innerWidth, 'overflow on ' + id);
  };
  const tick = () => new Promise(resolve => setTimeout(resolve, 30));
  try {
    let calls = 0;
    const response = (data, status = 200) => new Response(JSON.stringify(data), {status});
    window.fetch = async () => response({status:'empty'});
    screen('home');
    await validateAndFetchStatus('locker_01','test');
    screen('rent-form');
    byId('input-nama').value = 'Test';
    byId('input-no-hp').value = '081234567890';
    window.fetch = async () => {
      calls++;
      return response({unique_code:'AB123456', rental_id:'test', started_at:new Date()});
    };
    const submit = byId('form-rent').querySelector('button');
    submit.click();
    submit.click();
    await tick();
    expect(calls === 1, 'duplicate rent');
    screen('unique-code');
    Object.defineProperty(navigator, 'clipboard', {value:undefined});
    byId('btn-copy-code').click();
    await tick();
    expect(!byId('copy-feedback').hidden, 'copy fallback');
    document.querySelector('[data-action=go-to-session]').click();
    screen('session-active');
    expect(!byId('app-main').textContent.includes('AB123456') && state.uniqueCode === null && !JSON.stringify(localStorage).includes('AB123456'), 'residual code');
    backToHome();
    window.fetch = async () => response({status:'occupied', operating_hours:{mode:'closed',can_end_active_rental:true}});
    await validateAndFetchStatus('locker_01','test');
    screen('outside-hours');
    byId('btn-outside-hours-access').click();
    screen('access-code');
    expect(byId('access-continue').disabled && !byId('access-restriction').hidden, 'closed restriction');
    const end = document.querySelector('[value=end]');
    byId('input-access-code').value = 'ABCDEF';
    window.fetch = async () => response({},400);
    end.click();
    await tick();
    expect(byId('access-continue').disabled && !end.disabled && !byId('access-error').hidden, 'retry');
    window.fetch = async () => response({});
    end.click();
    await tick();
    screen('session-ending');
    window.fetch = async () => response({rental_status:'completed',total_duration_seconds:360});
    await pollRentalStatus();
    screen('session-ended');
    window.fetch = async () => response({code:'TOKEN_EXPIRED'},400);
    await validateAndFetchStatus('locker_01','test');
    screen('expired');
    parent.document.title = 'PASS ' + innerWidth;
  } catch (e) { parent.document.title = 'FAIL ' + e.message; }
}

const server = createServer((req,res) => {
  if (req.url === '/script.js' || req.url === '/style.css') {
    res.setHeader('Content-Type', req.url.endsWith('js') ? 'text/javascript' : 'text/css');
    return res.end(asset(req.url.slice(1)));
  }
  res.setHeader('Content-Type','text/html');
  if (req.url === '/360' || req.url === '/1280') {
    return res.end('<title>Testing</title><iframe width="' + req.url.slice(1) + '" height="800" src="/"></iframe>');
  }
  res.setHeader('Content-Security-Policy', "connect-src 'none'");
  res.end(asset('index.html').replace('</body>', '<script>(' + check + ')()</script></body>'));
});
server.listen(0, '127.0.0.1', async () => {
  try {
    for (const width of [360, 1280]) {
      const profile = mkdtempSync(join(tmpdir(), 'locker-web-'));
      try {
        const {stdout} = await execFile(chrome, ['--headless','--no-first-run',
          '--user-data-dir=' + profile, '--window-size=' + width + ',800',
          '--virtual-time-budget=2500','--dump-dom','http://127.0.0.1:' + server.address().port + '/' + width],
          {windowsHide:true,timeout:45000});
        const title = stdout.match(/<title>(.*?)<\/title>/)?.[1];
        if (title !== 'PASS ' + width) throw Error(title || 'No browser result');
        console.log(title);
      } finally {
        rmSync(profile, {recursive:true,force:true,maxRetries:5});
      }
    }
  } finally { server.close(); }
});
