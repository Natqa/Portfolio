// Bulk Lead Creation case page

// Videos (full flow, After shot): plays muted while it is on screen, pauses when it leaves; with reduced motion it
// shows the native controls instead of playing by itself
// A video with its own play/pause button (the full flow) stays paused once the user pauses it.
document.querySelectorAll('.cs-video').forEach((v) => {
  const btn = v.parentElement.querySelector('.cs-vctl');
  const calm = matchMedia('(prefers-reduced-motion: reduce)').matches;
  let userPaused = calm;
  const sync = () => {
    if (!btn) return;
    btn.classList.toggle('is-paused', v.paused);
    btn.setAttribute('aria-label', v.paused ? 'Play video' : 'Pause video');
    btn.setAttribute('aria-pressed', String(v.paused));
  };
  v.addEventListener('play', sync); v.addEventListener('pause', sync);
  if (btn) {
    btn.addEventListener('click', () => {
      if (v.paused) { userPaused = false; v.play().catch(() => {}); }
      else { userPaused = true; v.pause(); }
    });
    sync();
  }
  // Time bar: follows the video, and dragging it jumps to that point; using the button keeps it on screen
  const bar = v.parentElement.querySelector('.cs-vbar');
  if (bar) {
    const range = bar.querySelector('.cs-vbar__range');
    const time = bar.querySelector('.cs-vbar__time');
    const fmt = (s) => `${Math.floor(s / 60)}:${String(Math.floor(s % 60)).padStart(2, '0')}`;
    const show = () => {
      const d = v.duration || 0;
      const p = d ? v.currentTime / d : 0;
      range.value = Math.round(p * 1000);
      range.style.setProperty('--p', `${p * 100}%`);
      range.setAttribute('aria-valuetext', `${fmt(v.currentTime)} of ${fmt(d)}`);
      time.textContent = `${fmt(v.currentTime)} / ${fmt(d)}`;
    };
    ['timeupdate', 'loadedmetadata', 'seeked'].forEach((ev) => v.addEventListener(ev, show));
    range.addEventListener('input', () => {
      if (v.duration) v.currentTime = (range.value / 1000) * v.duration;
      show();
    });
    btn?.addEventListener('click', () => v.parentElement.classList.add('is-touched'));
    show();
  }
  if (calm && !btn) { v.controls = true; return; }
  new IntersectionObserver(([e]) => {
    if (e.isIntersecting) { if (!userPaused) v.play().catch(() => { if (!btn) v.controls = true; sync(); }); }
    else v.pause();
  }, { threshold: 0.2 }).observe(v);
});

// Before and After carousels: the same scroll-driven behaviour as Work on the home page. The block sticks in the
// middle of the screen, scrolling down slides the pain points sideways (eased so it glides), and once
// the last one is in view the page scrolls on. Dots and arrow keys move one pain point at a time.
// If the block is taller than the screen (or with reduced motion) it stays a normal swipeable row.
document.querySelectorAll('.cs-pin').forEach((pinBox) => {
  const sticky = pinBox.querySelector('.cs-sticky');
  const row = pinBox.querySelector('.cs-row');
  const dotsBox = pinBox.querySelector('.cs-dots');
  const section = pinBox.closest('.section');
  const tiles = [...row.children];
  const calm = matchMedia('(prefers-reduced-motion: reduce)');
  const pin = { on: false, start: 0, travel: 0, cur: 0, set: -1, raf: 0 };

  // page position ignoring transforms (the card-deck effect scales sections while they come in)
  const docTop = (el) => { let y = 0; for (let n = el; n; n = n.offsetParent) y += n.offsetTop; return y; };
  const stops = () => {
    const max = row.scrollWidth - row.clientWidth;
    return tiles.map((t) => Math.round(Math.min(t.offsetLeft - tiles[0].offsetLeft, max)));
  };

  const layout = () => {
    cancelAnimationFrame(pin.raf); pin.raf = 0;
    pinBox.classList.remove('is-pinned'); section.classList.remove('is-pinned');
    pin.travel = Math.max(0, Math.round(row.scrollWidth - row.clientWidth));
    const top = Math.max(80, (innerHeight - sticky.offsetHeight) / 2);
    pin.on = !calm.matches && pin.travel > 2 && sticky.offsetHeight + 80 <= innerHeight;
    if (pin.on) {
      pinBox.classList.add('is-pinned'); section.classList.add('is-pinned');
      pinBox.style.setProperty('--travel', `${pin.travel}px`);
      pinBox.style.setProperty('--stick', `${top}px`);
      // measured from the block itself: a stuck sticky element reports its shifted position
      pin.start = docTop(pinBox) - top;
      pin.cur = row.scrollLeft;
      drive();
    }
    update();
  };
  const glide = () => {
    pin.raf = 0;
    const target = Math.max(0, Math.min(pin.travel, scrollY - pin.start));
    const d = target - pin.cur;
    pin.cur = Math.abs(d) < 0.5 ? target : pin.cur + d * 0.14;
    row.scrollLeft = pin.cur;
    pin.set = row.scrollLeft;
    update();
    if (pin.cur !== target) pin.raf = requestAnimationFrame(glide);
  };
  const drive = () => { if (pin.on && !pin.raf) pin.raf = requestAnimationFrame(glide); };
  addEventListener('scroll', drive, { passive: true });
  // a sideways swipe or trackpad move while pinned: bring the page to the same point
  row.addEventListener('scroll', () => {
    update();
    if (!pin.on || Math.abs(row.scrollLeft - pin.set) < 2) return;
    cancelAnimationFrame(pin.raf); pin.raf = 0;
    pin.cur = pin.set = row.scrollLeft;
    scrollTo({ top: pin.start + row.scrollLeft, behavior: 'instant' });
  }, { passive: true });

  const moveTo = (left) => {
    const behavior = calm.matches ? 'auto' : 'smooth';
    if (pin.on) scrollTo({ top: pin.start + left, behavior });
    else row.scrollTo({ left, behavior });
  };
  const dots = tiles.map((t, n) => {
    const b = document.createElement('button');
    b.type = 'button';
    b.className = 'carousel__dot';
    b.setAttribute('aria-label', `${pinBox.id === 'after' ? 'Fix' : 'Pain point'} ${n + 1} of ${tiles.length}`);
    b.addEventListener('click', () => moveTo(stops()[n]));
    dotsBox.append(b);
    return b;
  });
  const current = () => {
    const s = stops(); let cur = 0;
    s.forEach((left, n) => { if (Math.abs(left - row.scrollLeft) < Math.abs(s[cur] - row.scrollLeft)) cur = n; });
    return cur;
  };
  function update() {
    const cur = current();
    dots.forEach((d, n) => { if (n === cur) d.setAttribute('aria-current', 'true'); else d.removeAttribute('aria-current'); });
  }
  row.addEventListener('keydown', (e) => {
    if (e.key !== 'ArrowRight' && e.key !== 'ArrowLeft') return;
    e.preventDefault();
    const n = Math.max(0, Math.min(tiles.length - 1, current() + (e.key === 'ArrowRight' ? 1 : -1)));
    moveTo(stops()[n]);
  });

  addEventListener('resize', layout);
  addEventListener('load', layout);
  calm.addEventListener('change', layout);
  tiles.forEach((t) => t.querySelectorAll('img').forEach((im) => { if (!im.complete) im.addEventListener('load', layout, { once: true }); }));
  layout();
});

// Floating case navigation: while case study 01–04 fills the screen, two pills at the bottom offer
// "All case studies" (back to the cards) and the next case (case 04 leads on to the Outcome).
(() => {
  const bar = document.querySelector('.cs-float');
  if (!bar) return;
  const next = bar.querySelector('.cs-float__btn--next');
  const label = next.querySelector('.cs-float__next');
  const cases = [...document.querySelectorAll('.cs-case-section')];
  const order = [...cases.map((c) => c.id), 'outcome'];
  bar.hidden = false;
  let cur = null;
  const update = () => {
    // page positions ignoring transforms (the card-deck effect scales sections while they come in)
    const docTop = (el) => { let y = 0; for (let n = el; n; n = n.offsetParent) y += n.offsetTop; return y; };
    const mid = scrollY + innerHeight / 2;
    const hit = cases.find((c) => { const t = docTop(c); return t <= mid && t + c.offsetHeight >= mid; });
    bar.classList.toggle('is-on', !!hit);
    bar.inert = !hit;
    if (!hit || hit.id === cur) return;
    cur = hit.id;
    const to = order[order.indexOf(cur) + 1];
    next.href = `#${to}`;
    label.textContent = to === 'outcome' ? 'See the outcome' : `Next: Case ${to.slice(-2)}`;
  };
  addEventListener('scroll', update, { passive: true });
  addEventListener('resize', update);
  update();
})();

// Flow strip: plays every time it comes well into view (after the section has faded in), and resets once it
// has left the screen, so coming back (e.g. via "All case studies") plays it again
(() => {
  const steps = document.querySelector('.cs-steps');
  if (!steps || !('IntersectionObserver' in window)) return;
  steps.classList.add('is-anim');
  let t;
  new IntersectionObserver(([e]) => {
    clearTimeout(t);
    if (e.isIntersecting && !steps.classList.contains('is-play')) t = setTimeout(() => steps.classList.add('is-play'), 450);
  }, { rootMargin: '0px 0px -25% 0px', threshold: 0.75 }).observe(steps);
  new IntersectionObserver(([e]) => {
    if (!e.isIntersecting) { clearTimeout(t); steps.classList.remove('is-play'); }
  }, { threshold: 0 }).observe(steps);
})();

// Before/after slider (leads page): drag the handle or anywhere on the picture (mouse, pen, touch);
// arrow keys move it 5%, Home/End go to the ends. The original layer is cut at --x.
document.querySelectorAll('.ba__stage').forEach((stage) => {
  const handle = stage.querySelector('.ba__handle');
  const set = (p) => {
    p = Math.max(0, Math.min(100, p));
    stage.style.setProperty('--x', `${p}%`);
    handle.setAttribute('aria-valuenow', String(Math.round(p)));
    handle.setAttribute('aria-valuetext', `${Math.round(p)}% original, ${Math.round(100 - p)}% new`);
  };
  const fromEvent = (e) => { const r = stage.getBoundingClientRect(); set(((e.clientX - r.left) / r.width) * 100); };
  let dragging = false;
  stage.addEventListener('pointerdown', (e) => { dragging = true; stage.setPointerCapture(e.pointerId); fromEvent(e); handle.focus({ preventScroll: true }); });
  stage.addEventListener('pointermove', (e) => { if (dragging) fromEvent(e); });
  const stop = () => { dragging = false; };
  stage.addEventListener('pointerup', stop); stage.addEventListener('pointercancel', stop);
  handle.addEventListener('keydown', (e) => {
    const now = Number(handle.getAttribute('aria-valuenow'));
    const step = { ArrowLeft: -5, ArrowDown: -5, ArrowRight: 5, ArrowUp: 5 }[e.key];
    if (step) { set(now + step); e.preventDefault(); }
    else if (e.key === 'Home') { set(0); e.preventDefault(); }
    else if (e.key === 'End') { set(100); e.preventDefault(); }
  });
});
