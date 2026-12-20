'use strict';
(() => {
  const el = id => document.getElementById(id);
  const canvas = el('canvas'), screen = el('screen'), guide = el('guide');
  const warn = msg => { el('warning').textContent = msg; el('warning').hidden = !msg; };
  const focus = () => canvas.focus({preventScroll:true});
  let send, muted = false, ready = false, started = false;
  window.marketLocked = window.marketDenied = window.marketFullscreen = false;
  window.marketConnect = (callback, persistent) => {
    send = callback;
    if (!persistent) warn('浏览器未启用持久存储，关闭页面后进度可能丢失。');
  };
  window.marketMode = mode => { document.body.dataset.mode = String(mode); };
  window.marketReady = () => {
    ready = true;
    requestAnimationFrame(() => requestAnimationFrame(() => {
      el('loading').hidden = true;
      send?.('volume',muted);
      if (!guide.open) focus();
    }));
  };
  window.marketToggle = () => {
    try {
      const change = document.fullscreenElement ? document.exitFullscreen() : screen.requestFullscreen();
      change.catch(() => warn('浏览器未允许全屏，可在普通窗口继续玩。'));
    } catch { warn('当前浏览器不支持全屏。'); }
  };
  window.marketHelp = () => {
    if (document.pointerLockElement) document.exitPointerLock();
    if (!guide.open) guide.showModal();
  };
  window.marketImport = () => { el('item').value=''; el('item').click(); };
  el('item').onchange = async e => {
    const file = e.target.files[0];
    if (!file || !/\.glb$/i.test(file.name)) return;
    try {
      if (file.size > 4194304) send('import','',new ArrayBuffer(0));
      else send('import',file.name.slice(0,-4),await file.arrayBuffer());
    } catch { warn('读取失败，请重新选择本地 GLB。'); }
    focus();
  };
  el('help').onclick = window.marketHelp;
  el('dismiss').onclick = () => guide.close();
  guide.onclose = focus;
  el('reload').onclick = () => location.reload();
  el('full').onclick = window.marketToggle;
  el('sound').onclick = () => {
    muted = !muted;
    el('waves').setAttribute('d', muted ? 'M17 10l4 4m0-4-4 4' : 'M16 9q3 3 0 6M19 6q6 6 0 12');
    el('sound').querySelector('span').textContent = muted?'声音关':'声音开';
    el('sound').setAttribute('aria-pressed',String(muted));
    el('sound').title = muted ? '开启声音' : '静音';
    el('sound').setAttribute('aria-label',el('sound').title);
    send?.('volume',muted);
    focus();
  };
  document.addEventListener('fullscreenchange',() => {
    window.marketFullscreen = !!document.fullscreenElement;
    send?.('fullscreen',window.marketFullscreen);
    focus();
  });
  document.addEventListener('pointerlockchange',() => {
    window.marketLocked = document.pointerLockElement === canvas;
    if (window.marketLocked) focus();
  });
  document.addEventListener('pointerlockerror',() => { window.marketDenied = true; });
  function pause() {
    if (ready && document.body.dataset.mode==='1') send?.('blur');
  }
  window.addEventListener('blur',pause);
  document.addEventListener('visibilitychange',() => { if (document.hidden) pause(); });
  canvas.addEventListener('contextmenu', e=>e.preventDefault());
  canvas.addEventListener('wheel',e=>e.preventDefault(),{passive:false});
  canvas.addEventListener('keydown',e=>{
    if (['Tab','Space','ArrowDown','ArrowUp','F1','F5'].includes(e.code)) e.preventDefault();
  });
  function fail(msg) {
    ready = false;
    el('loading').hidden = false;
    el('status').textContent='暂时无法开店';
    el('info').textContent=msg;
    el('fill').parentElement.hidden=true;
    el('reload').hidden=false;
  }
  canvas.addEventListener('webglcontextlost',()=>fail('图形环境已中断，请刷新后重试。'));
  function load() {
    if(started) return;
    started = true;
    el('mobileStart').hidden=true;
    el('status').textContent='惠民鲜市正在备货';
    if (typeof Engine==='undefined') return fail('无法下载游戏引擎，请检查网络连接。');
    const missing = Engine.getMissingFeatures({threads:false});
    if(missing.length) return fail('请启用图形加速，并使用支持 WebGL 2 和 WebAssembly 的桌面浏览器。');
    const engine = new Engine(config);
    let ratio = 0;
    engine.startGame({canvas, onProgress(now,total){
      if (total > 0) ratio = Math.max(ratio,Math.min(1,now/total));
      el('fill').style.width = (ratio*100)+'%';
      el('info').textContent = ratio>=1 ? '正在布置货架 · 首次启动可能需要半分钟' : '请使用电脑键盘和鼠标 · 已加载 '+Math.floor(100*ratio)+'%';
    }, onExit(code) { if(code) fail('游戏意外中断，请刷新重试。'); }}).catch(e=>{
      console.error(e);
      fail('载入失败，请检查网络、图形加速或刷新后重试。');
    });
  }
  if (matchMedia('(pointer: coarse) and (hover: none)').matches) {
    el('status').textContent='请用电脑打开试玩';
    el('info').textContent='需要键盘和鼠标 · 约 44 MB · 无触屏操作';
    el('mobileStart').hidden=false;
    el('mobileStart').onclick=load;
  } else load();
})();
