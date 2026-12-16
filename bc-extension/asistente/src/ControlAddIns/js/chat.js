/* Business Assistant chat window (control add-in KBA Chat; taken from Kosmos Nomina v5.52).
   AL sends HTML already escaped by KBA Assistant Mgt; links are <a data-link="N"> and come back with LinkClicked(N).
   SetSuggestions takes a JSON array of questions, or of groups {"g": "title", "q": ["question", ...]}.
   v5.43: Kosmo, the astronaut of the assistant (helmet D2, marketing/kosmos_intelligence/kosmo.py), as an inline SVG:
   - gestures: blinks every few seconds, winks and waves when the chat opens, thinks while AL is busy, smiles when an answer arrives,
     alert face when the answer has data-mood="alert", "lost signal" face with data-mood="weak" (nothing found);
   - short phrases in a small bubble (2.5 s, one per moment); out loud only AFTER the user asked something in this chat (never on open,
     never by itself), with the voice of the browser, if Business Assistant Setup allows it (SetVoice) and the user did not mute it (button, kept in
     this browser);
   - FactBox mode (SetCompact): Kosmo goes to the header, suggestions start folded;
   - support box under the chat: the user describes the problem and AL saves it with the screen and record (SetContext) of the page.
   Respects prefers-reduced-motion. */
(function () {
  var root = document.getElementById('controlAddIn');
  var css = '' +
    '.kc{position:relative;font-family:"Segoe UI",Arial,sans-serif;display:flex;flex-direction:column;height:100%;background:#F5F7FB;color:#1E2633;box-sizing:border-box}' +
    '.kc-head{background:#0F2A4A;color:#fff;padding:8px 14px;display:flex;align-items:center;gap:12px}' +
    '.kc-logo{height:40px;width:auto;max-width:150px;background:#fff;border-radius:8px;padding:3px 8px;object-fit:contain}' +
    '.kc-title{font-weight:700;font-size:15px}.kc-sub{font-size:11px;opacity:.85}' +
    '.kc-voice{margin-left:auto;background:transparent;border:1px solid rgba(255,255,255,.45);color:#fff;border-radius:14px;padding:2px 9px;font-size:13px;cursor:pointer;line-height:1.4}' +
    '.kc-voice.off{opacity:.55}' +
    '.kc-ctx{font-size:11px;color:#0F2A4A;background:#E6F7F1;border-bottom:1px solid #C9EBDD;padding:4px 12px;display:none;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}' +
    '.kc-msgs{flex:1;overflow-y:auto;padding:12px;display:flex;flex-direction:column;gap:8px}' +
    '.kc-m{max-width:86%;padding:8px 12px;border-radius:12px;font-size:13px;line-height:1.45;white-space:normal;word-wrap:break-word}' +
    '.kc-user{align-self:flex-end;background:#2A5BD7;color:#fff;border-bottom-right-radius:3px}' +
    '.kc-bot{align-self:flex-start;background:#fff;border:1px solid #DCE3EE;border-bottom-left-radius:3px}' +
    '.kc-bot ol{margin:6px 0 4px 18px;padding:0}.kc-bot li{margin:2px 0}.kc-bot b{color:#0F2A4A}' +
    '.kc-bot a{color:#2A5BD7;font-weight:600;cursor:pointer;text-decoration:none;border-bottom:1px dashed #2A5BD7}' +
    '.kc-bot .kc-tag{display:inline-block;font-size:10px;background:#EEF1F3;color:#5F6B73;border-radius:8px;padding:1px 7px;margin-top:4px}' +
    '.kc-bot .kc-cat{display:block;margin-top:6px;font-size:11px;font-weight:700;color:#5F6B73;text-transform:uppercase;letter-spacing:.03em}' +
    '.kc-bot table{border-collapse:collapse;margin-top:6px;font-size:12px}.kc-bot td{border-bottom:1px solid #EEF1F3;padding:2px 8px 2px 0}' +
    '.kc-sbar{display:flex;align-items:center;justify-content:space-between;padding:4px 12px 0;font-size:11px;color:#5F6B73}' +
    '.kc-toggle{cursor:pointer;color:#2A5BD7;font-weight:600}' +
    '.kc-sugg{padding:2px 12px 8px;max-height:150px;overflow-y:auto}' +
    '.kc-grp{font-size:10px;font-weight:700;color:#5F6B73;text-transform:uppercase;letter-spacing:.04em;margin:6px 0 3px}' +
    '.kc-chips{display:flex;flex-wrap:wrap;gap:6px}' +
    '.kc-chip{background:#fff;border:1px solid #2A5BD7;color:#2A5BD7;border-radius:14px;padding:3px 10px;font-size:12px;cursor:pointer}' +
    '.kc-chip:hover{background:#2A5BD7;color:#fff}' +
    '.kc-input{display:flex;gap:8px;padding:10px;border-top:1px solid #DCE3EE;background:#fff}' +
    '.kc-input textarea{flex:1;resize:none;border:1px solid #C9D1D6;border-radius:8px;padding:8px;font:13px "Segoe UI",Arial;height:38px}' +
    '.kc-input button,.kc-sup button{background:#2A5BD7;color:#fff;border:0;border-radius:8px;padding:0 16px;font-weight:600;cursor:pointer}' +
    '.kc-input button:disabled,.kc-sup button:disabled{background:#9AAFD9;cursor:default}' +
    '.kc-typing{align-self:flex-start;color:#5F6B73;font-size:12px;padding:2px 6px;display:none}' +
    '.kc-suplink{font-size:11px;color:#5F6B73;padding:0 12px 4px;background:#fff;cursor:pointer}' +
    '.kc-suplink b{color:#2A5BD7}.kc-suplink.hint b{animation:kkPulse 1s ease-in-out 3}' +
    '.kc-sup{display:none;background:#FFF7E6;border-top:1px solid #F3D9A4;padding:8px 12px;font-size:12px}' +
    '.kc-sup textarea{width:100%;box-sizing:border-box;resize:vertical;border:1px solid #E2C27D;border-radius:8px;padding:6px;font:12px "Segoe UI",Arial;height:56px;margin:4px 0}' +
    '.kc-sup .kc-suprow{display:flex;gap:8px;align-items:center}.kc-sup .kc-supnote{color:#7C5A12;font-size:10px;flex:1}' +
    '.kc-sup button{height:28px}.kc-sup .kc-cancel{background:transparent;color:#7C5A12;padding:0 6px}' +
    '.kc-foot{font-size:10px;color:#8A949B;text-align:right;padding:0 12px 6px;background:#fff}' +
    // Kosmo
    '.kc-body{flex:1;display:flex;min-height:0}.kc-body .kc-msgs{flex:1}' +
    '.kc-side{width:118px;flex:0 0 118px;display:flex;align-items:flex-end;justify-content:center;padding:0 4px 6px 0}' +
    '.kk{width:110px;height:auto;overflow:visible}.kk-fly{animation:kkFloat 3.4s ease-in-out infinite}' +
    '.kk-sh{transform-box:fill-box;transform-origin:center;animation:kkShadow 3.4s ease-in-out infinite}' +
    '.kk-eye{transform-box:fill-box;transform-origin:center;transition:transform .08s}' +
    '.kk.blink .kk-eye,.kk.wink .kk-eye.r{transform:scaleY(.12)}' +
    '.kk-wave{animation:kkWave 2.4s ease-in-out infinite}.kk-w2{animation-delay:.3s}.kk-w3{animation-delay:.6s}' +
    '.kk.weak .kk-wave{animation:none;opacity:.15}' +
    '.kk-arm{transform-box:view-box;transform-origin:86px 90px}.kk.hello .kk-arm{animation:kkHello .5s ease-in-out 4 alternate}' +
    '.kk.thinking .kk-mic,.kk.talk .kk-mic{animation:kkMic .6s steps(2) infinite}.kk-dots{opacity:0;transition:opacity .2s}.kk.thinking .kk-dots{opacity:1}' +
    '.kk-wrap{position:relative}.kk-say{position:absolute;right:0;bottom:152px;width:max-content;max-width:170px;background:#fff;border:1px solid #2ED6A0;color:#0F2A4A;font-size:11px;font-weight:600;' +
    'padding:5px 9px;border-radius:10px;box-shadow:0 2px 8px rgba(15,42,74,.15);opacity:0;transform:translateY(4px);transition:opacity .25s,transform .25s;pointer-events:none;z-index:5}' +
    '.kk-say.on{opacity:1;transform:none}.kk-say.alert{border-color:#FFC43D}' +
    // FactBox mode
    '.kc.compact .kc-head{padding:6px 10px;gap:8px}.kc.compact .kc-logo{display:none}.kc.compact .kc-title{font-size:13px}' +
    '.kc.compact .kc-side{display:none}.kc.compact .kc-kslot{width:46px;flex:0 0 46px;height:46px;overflow:visible}.kc.compact .kk{width:46px}' +
    '.kc.compact .kk-sh{display:none}.kc.compact .kc-m{max-width:94%;font-size:12px}.kc.compact .kk-say{top:50px;bottom:auto;left:0;right:auto}' +
    '.kc-kslot{display:none}.kc.compact .kc-kslot{display:block}' +
    '@keyframes kkFloat{0%,100%{transform:translateY(0)}50%{transform:translateY(-7px)}}' +
    '@keyframes kkShadow{0%,100%{transform:scaleX(1);opacity:.35}50%{transform:scaleX(.8);opacity:.2}}' +
    '@keyframes kkWave{0%,100%{opacity:.25}50%{opacity:1}}' +
    '@keyframes kkHello{from{transform:rotate(-8deg)}to{transform:rotate(14deg)}}' +
    '@keyframes kkMic{0%{opacity:1}100%{opacity:.2}}@keyframes kkPulse{0%,100%{opacity:1}50%{opacity:.3}}' +
    '@media (prefers-reduced-motion:reduce){.kk-fly,.kk-sh,.kk-wave,.kk.hello .kk-arm,.kk.thinking .kk-mic,.kk.talk .kk-mic,.kc-suplink.hint b{animation:none}}' +
    '@media (max-width:520px){.kc:not(.compact) .kc-side{display:none}}';
  var style = document.createElement('style');
  style.textContent = css;
  document.head.appendChild(style);

  var TXT = {
    es: { placeholder: 'Escribe tu pregunta… (escribe «temas» para ver todo lo que sé)', send: 'Enviar', sugg: 'Sugerencias', hide: 'ocultar', show: 'mostrar',
      supLink: '¿Algo falló o no encuentras algo? <b>Pedir soporte</b>', supTitle: 'Pedir soporte', supPh: 'Describe qué estabas haciendo, qué esperabas y qué pasó.',
      supNote: 'Se envía con esta pantalla, el registro, tu última pregunta y el último error. No escribas contraseñas ni cuentas bancarias.',
      supSend: 'Enviar a soporte', supCancel: 'Cancelar', where: 'Pantalla', voiceOn: 'Silenciar a Kosmo', voiceOff: 'Activar la voz de Kosmo',
      hello: '¡Bip! Listo para ayudarte.', think: 'Revisando la contabilidad…', found: '¡Lo encontré!', alert: 'Ojo: hay algo que revisar.',
      weak: 'Señal débil… prueba con otras palabras.', supOk: 'Listo, ya está con soporte.', supFail: 'Lo guardé; lo envío después.' },
    en: { placeholder: 'Write your question… (write «topics» to see everything I know)', send: 'Send', sugg: 'Suggestions', hide: 'hide', show: 'show',
      supLink: 'Something failed or you cannot find it? <b>Ask for support</b>', supTitle: 'Ask for support', supPh: 'Describe what you were doing, what you expected and what happened.',
      supNote: 'It is sent with this screen, the record, your last question and the last error. Do not write passwords or bank accounts.',
      supSend: 'Send to support', supCancel: 'Cancel', where: 'Screen', voiceOn: 'Mute Kosmo', voiceOff: 'Turn on the voice of Kosmo',
      hello: 'Beep! Ready to help.', think: 'Scanning the books…', found: 'Found it!', alert: 'Heads up: something to review.',
      weak: 'Weak signal… try other words.', supOk: 'Done, it is with support.', supFail: 'Saved; I will send it later.' }
  };
  var lang = 'es';
  function t(k) { return TXT[lang][k]; }

  // Kosmo: same drawing as kosmo.py (glass helmet, radar-wave antenna, astronaut headset, emblem on the chest, Mexico patch).
  var KOSMO = '<svg class="kk" id="kcK" viewBox="0 -10 124 166" role="img" aria-label="Kosmo">' +
    '<ellipse class="kk-sh" cx="62" cy="150" rx="28" ry="4" fill="#0A1432"/>' +
    '<g class="kk-fly">' +
    '<line x1="78" y1="30" x2="98" y2="7" stroke="#96A5BE" stroke-width="3" stroke-linecap="round"/>' +
    '<path class="kk-wave" d="M91 2 A9 9 0 0 1 105 2" stroke="#2ED6A0" stroke-width="2.4" fill="none" stroke-linecap="round"/>' +
    '<path class="kk-wave kk-w2" d="M87 -2 A14 14 0 0 1 109 -2" stroke="#2ED6A0" stroke-width="2.4" fill="none" stroke-linecap="round"/>' +
    '<path class="kk-wave kk-w3" d="M83 -6 A19 19 0 0 1 113 -6" stroke="#2ED6A0" stroke-width="2.4" fill="none" stroke-linecap="round"/>' +
    '<circle cx="98" cy="7" r="4" fill="#FFC43D"/>' +
    '<path d="M40 88 Q40 82 48 82 H76 Q84 82 84 88 L80 124 H44 Z" fill="#EEF2FA" stroke="#CDD6E8" stroke-width="1.5"/>' +
    '<rect x="42" y="116" width="40" height="6" rx="3" fill="#15346E"/><rect x="59" y="116.5" width="6" height="5" fill="#FFC43D"/>' +
    '<circle cx="62" cy="99" r="9.5" fill="#060E24"/>' +
    '<circle cx="62" cy="99" r="7.5" fill="none" stroke="#2ED6A0" stroke-width="1.2" stroke-dasharray="1.6 1.4"/>' +
    '<path d="M58.5 103 V95 L65.5 103 V95" stroke="#E8FFF6" stroke-width="1.6" fill="none" stroke-linejoin="round"/>' +
    '<path d="M38 90 L31 108 L33 122" stroke="#CDD6E8" stroke-width="11" fill="none" stroke-linecap="round" stroke-linejoin="round"/>' +
    '<path d="M38 90 L31 108 L33 122" stroke="#EEF2FA" stroke-width="8.5" fill="none" stroke-linecap="round" stroke-linejoin="round"/>' +
    '<circle cx="33" cy="124" r="6" fill="#15346E"/><circle cx="33" cy="124" r="4.5" fill="#E2EAF8"/>' +
    '<circle cx="34" cy="101" r="3.6" fill="#081432" stroke="#FFC43D" stroke-width="1"/>' +
    '<ellipse cx="38" cy="89" rx="7" ry="5.5" fill="#15346E"/>' +
    '<g class="kk-arm"><path d="M86 90 L100 96 L104 78" stroke="#CDD6E8" stroke-width="11" fill="none" stroke-linecap="round" stroke-linejoin="round"/>' +
    '<path d="M86 90 L100 96 L104 78" stroke="#EEF2FA" stroke-width="8.5" fill="none" stroke-linecap="round" stroke-linejoin="round"/>' +
    '<circle cx="104" cy="75" r="6" fill="#15346E"/><circle cx="104" cy="75" r="4.5" fill="#E2EAF8"/></g>' +
    '<ellipse cx="86" cy="89" rx="7" ry="5.5" fill="#15346E"/>' +
    '<circle cx="62" cy="50" r="34" fill="#D2E6FF" fill-opacity=".35" stroke="#C8E1FF" stroke-width="2"/>' +
    '<rect x="35" y="30" width="54" height="44" rx="18" fill="#EEF2FA" stroke="#CDD6E8" stroke-width="1.5"/>' +
    '<path d="M37 50 A25 22 0 0 1 87 50" stroke="#15346E" stroke-width="3.5" fill="none"/>' +
    '<rect x="40" y="38" width="44" height="30" rx="11" fill="#0A1228"/>' +
    '<rect x="33" y="44" width="7" height="14" rx="3" fill="#15346E"/><circle cx="36.5" cy="51" r="1.6" fill="#2ED6A0"/>' +
    '<rect x="84" y="44" width="7" height="14" rx="3" fill="#15346E"/><circle cx="87.5" cy="51" r="1.6" fill="#2ED6A0"/>' +
    '<g id="kkFace"></g>' +
    '<path d="M35 57 Q37 68 45 69" stroke="#96A5BE" stroke-width="1.8" fill="none"/>' +
    '<rect x="44" y="67" width="7" height="4" rx="2" fill="#15346E"/><circle class="kk-mic" cx="50" cy="69" r="1.7" fill="#FFC43D"/>' +
    '<path d="M38 36 A30 30 0 0 1 52 22" stroke="#fff" stroke-opacity=".75" stroke-width="2.5" fill="none" stroke-linecap="round"/>' +
    '<g class="kk-dots" fill="#D6E2F5"><circle cx="92" cy="34" r="1.6"/><circle cx="97" cy="28" r="2.3"/></g>' +
    '</g></svg>';
  var FACES = {
    normal: '<rect class="kk-eye l" x="50" y="45" width="6" height="9" rx="3" fill="#2ED6A0"/>' +
      '<rect class="kk-eye r" x="68" y="45" width="6" height="9" rx="3" fill="#2ED6A0"/>' +
      '<path d="M55 59 Q62 64 69 59" stroke="#2ED6A0" stroke-width="2.4" fill="none" stroke-linecap="round"/>',
    happy: '<path d="M49 51 Q53 46 57 51 M67 51 Q71 46 75 51" stroke="#2ED6A0" stroke-width="2.4" fill="none" stroke-linecap="round"/>' +
      '<path d="M54 57 Q62 66 70 57 Z" fill="#2ED6A0"/>',
    thinking: '<rect class="kk-eye l" x="50" y="43" width="6" height="9" rx="3" fill="#2ED6A0"/>' +
      '<rect class="kk-eye r" x="68" y="43" width="6" height="9" rx="3" fill="#2ED6A0"/>' +
      '<path d="M57 61 L68 59" stroke="#2ED6A0" stroke-width="2.4" stroke-linecap="round"/>',
    alert: '<rect class="kk-eye l" x="49" y="43" width="8" height="12" rx="4" fill="#FFC43D"/>' +
      '<rect class="kk-eye r" x="67" y="43" width="8" height="12" rx="4" fill="#FFC43D"/>' +
      '<circle cx="62" cy="61" r="2.4" stroke="#FFC43D" stroke-width="1.8" fill="none"/>',
    weak: '<path d="M50 49 h6 M68 49 h6" stroke="#2ED6A0" stroke-width="2.4" stroke-linecap="round"/>' +
      '<path d="M55 62 Q62 58 69 62" stroke="#2ED6A0" stroke-width="2.4" fill="none" stroke-linecap="round"/>'
  };

  var logoUrl = '';
  try { logoUrl = Microsoft.Dynamics.NAV.GetImageResource('src/ControlAddIns/img/kba_logo.png'); } catch (e) { logoUrl = ''; }
  root.innerHTML = '<div class="kc" id="kcR"><div class="kc-head">' +
    (logoUrl ? '<img class="kc-logo" id="kcL" alt="Business Assistant">' : '') +
    '<div class="kc-kslot" id="kcKS"></div>' +
    '<div><div class="kc-title" id="kcT">Business Assistant</div>' +
    '<div class="kc-sub" id="kcS">de KOSMOS TEK</div></div><button class="kc-voice" id="kcV" style="display:none">🔊</button></div>' +
    '<div class="kc-ctx" id="kcC"></div>' +
    '<div class="kc-body"><div class="kc-msgs" id="kcM"></div><div class="kc-side" id="kcSide"><div class="kk-wrap" id="kcKW">' + KOSMO + '<div class="kk-say" id="kcSay"></div></div></div></div>' +
    '<div class="kc-typing" id="kcW">…</div>' +
    '<div class="kc-sbar"><span id="kcGT"></span><span class="kc-toggle" id="kcGX"></span></div>' +
    '<div class="kc-sugg" id="kcG"></div><div class="kc-input"><textarea id="kcI"></textarea>' +
    '<button id="kcB"></button></div>' +
    '<div class="kc-suplink" id="kcSL"></div>' +
    '<div class="kc-sup" id="kcSP"><b id="kcST"></b><div id="kcSC" style="color:#7C5A12;font-size:11px"></div><textarea id="kcSD"></textarea>' +
    '<div class="kc-suprow"><span class="kc-supnote" id="kcSN"></span><button class="kc-cancel" id="kcSX"></button><button id="kcSB"></button></div></div>' +
    '<div class="kc-foot">Business Assistant · Parte de KOSMOS TEK Software Grupo</div></div>';
  if (logoUrl) document.getElementById('kcL').src = logoUrl;
  function $(id) { return document.getElementById(id); }
  var shell = $('kcR'), msgs = $('kcM'), input = $('kcI'), btn = $('kcB'), sugg = $('kcG'), typing = $('kcW'), toggle = $('kcGX');
  var say = $('kcSay'), voiceBtn = $('kcV'), supLink = $('kcSL'), supPanel = $('kcSP'), supText = $('kcSD'), supBtn = $('kcSB');
  var hidden = false, compact = false, screenName = '', contextText = '';

  function paintTexts() {
    input.placeholder = t('placeholder'); btn.textContent = t('send');
    $('kcGT').textContent = t('sugg'); toggle.textContent = hidden ? t('show') : t('hide');
    supLink.innerHTML = t('supLink'); $('kcST').textContent = t('supTitle'); supText.placeholder = t('supPh');
    $('kcSN').textContent = t('supNote'); supBtn.textContent = t('supSend'); $('kcSX').textContent = t('supCancel');
    paintContext(); paintVoice();
  }

  // ---------------- Kosmo's moods, phrases and voice
  var kosmo = $('kcK'), face = $('kkFace'), moodTimer = null, sayTimer = null;
  var voiceAllowed = false, voiceOn = true, askedOnce = false, lastSaid = '';
  try { voiceOn = window.localStorage.getItem('kosmoVoice') !== 'off'; } catch (e) { voiceOn = true; }
  function setFace(name) {
    face.innerHTML = FACES[name] || FACES.normal;
    ['thinking', 'weak'].forEach(function (c) { if (name === c) kosmo.classList.add(c); else kosmo.classList.remove(c); });
  }
  function flash(cls, ms) { kosmo.classList.add(cls); setTimeout(function () { kosmo.classList.remove(cls); }, ms); }
  function mood(name, ms) {
    clearTimeout(moodTimer);
    setFace(name);
    if (ms) moodTimer = setTimeout(function () { setFace('normal'); }, ms);
  }
  function bubble(key, isAlert) {
    var text = t(key);
    say.textContent = text;
    if (isAlert) say.classList.add('alert'); else say.classList.remove('alert');
    say.classList.add('on');
    clearTimeout(sayTimer);
    sayTimer = setTimeout(function () { say.classList.remove('on'); }, 2500);
    return text;
  }
  function pickVoice() {
    var list = window.speechSynthesis.getVoices() || [], want = lang === 'en' ? ['Zira', 'Jenny', 'Aria'] : ['Sabina', 'Dalia', 'Raul'];
    var prefix = lang === 'en' ? 'en' : 'es-MX', i, j;
    for (j = 0; j < want.length; j++)
      for (i = 0; i < list.length; i++)
        if (list[i].name.indexOf(want[j]) >= 0 && list[i].lang.indexOf(prefix.substr(0, 2)) === 0) return list[i];
    for (i = 0; i < list.length; i++) if (list[i].lang.indexOf(prefix) === 0) return list[i];
    for (i = 0; i < list.length; i++) if (list[i].lang.indexOf(prefix.substr(0, 2)) === 0) return list[i];
    return null;
  }
  function beep(freq, at, ctx) {
    var o = ctx.createOscillator(), g = ctx.createGain();
    o.frequency.value = freq; g.gain.value = 0.05;
    o.connect(g); g.connect(ctx.destination);
    o.start(ctx.currentTime + at); o.stop(ctx.currentTime + at + 0.09);
  }
  // Out loud only when the user already asked something in this chat, the company allows it and the user did not mute Kosmo.
  function speak(text) {
    if (!voiceAllowed || !voiceOn || !askedOnce || !window.speechSynthesis || text === lastSaid) return;
    lastSaid = text;
    try {
      var Ctx = window.AudioContext || window.webkitAudioContext, ctx = Ctx ? new Ctx() : null;
      if (ctx) beep(1250, 0, ctx);
      var u = new window.SpeechSynthesisUtterance(text), v = pickVoice();
      if (v) u.voice = v;
      u.lang = lang === 'en' ? 'en-US' : 'es-MX'; u.pitch = 1.15; u.rate = 1.05; u.volume = 0.9;
      u.onstart = function () { kosmo.classList.add('talk'); };
      u.onend = function () { kosmo.classList.remove('talk'); if (ctx) { beep(900, 0, ctx); setTimeout(function () { ctx.close(); }, 400); } };
      window.speechSynthesis.cancel();
      setTimeout(function () { window.speechSynthesis.speak(u); }, ctx ? 140 : 0);
    } catch (e) { /* no voice in this browser: the bubble is enough */ }
  }
  function paintVoice() {
    voiceBtn.style.display = voiceAllowed && window.speechSynthesis ? 'inline-block' : 'none';
    voiceBtn.textContent = voiceOn ? '🔊' : '🔈';
    voiceBtn.title = voiceOn ? t('voiceOn') : t('voiceOff');
    if (voiceOn) voiceBtn.classList.remove('off'); else voiceBtn.classList.add('off');
  }
  voiceBtn.addEventListener('click', function () {
    voiceOn = !voiceOn;
    try { window.localStorage.setItem('kosmoVoice', voiceOn ? 'on' : 'off'); } catch (e) { /* private window */ }
    if (!voiceOn && window.speechSynthesis) window.speechSynthesis.cancel();
    paintVoice();
  });
  function blinkLoop() { setTimeout(function () { flash('blink', 150); blinkLoop(); }, 3500 + Math.random() * 2500); }
  setFace('normal');
  blinkLoop();
  setTimeout(function () { if (askedOnce) return; flash('wink', 700); flash('hello', 2100); bubble('hello'); }, 600);   // text only, never out loud

  // ---------------- context and support
  function paintContext() {
    var c = $('kcC'), s = screenName + (contextText ? ' · ' + contextText : '');
    c.textContent = s ? '📍 ' + s : '';
    c.style.display = s && compact ? 'block' : 'none';
    $('kcSC').textContent = s ? t('where') + ': ' + s : '';
  }
  supLink.addEventListener('click', function () {
    supPanel.style.display = supPanel.style.display === 'block' ? 'none' : 'block';
    supLink.classList.remove('hint');
    if (supPanel.style.display === 'block') supText.focus();
  });
  $('kcSX').addEventListener('click', function () { supPanel.style.display = 'none'; });
  supBtn.addEventListener('click', function () {
    var d = (supText.value || '').trim();
    if (!d || supBtn.disabled) return;
    supBtn.disabled = true;
    askedOnce = true;
    Microsoft.Dynamics.NAV.InvokeExtensibilityMethod('SupportRequested', [d]);
  });

  // ---------------- chat
  function send(text) {
    text = (text || '').trim();
    if (!text || btn.disabled) return;
    input.value = '';
    askedOnce = true;
    lastSaid = '';
    Microsoft.Dynamics.NAV.InvokeExtensibilityMethod('Ask', [text]);
  }
  btn.addEventListener('click', function () { send(input.value); });
  input.addEventListener('keydown', function (e) { if (e.key === 'Enter' && !e.shiftKey) { e.preventDefault(); send(input.value); } });
  msgs.addEventListener('click', function (e) {
    var a = e.target.closest ? e.target.closest('a[data-link]') : null;
    if (a) { e.preventDefault(); Microsoft.Dynamics.NAV.InvokeExtensibilityMethod('LinkClicked', [parseInt(a.getAttribute('data-link'), 10)]); }
  });
  sugg.addEventListener('click', function (e) {
    if (e.target.classList.contains('kc-chip')) send(e.target.getAttribute('data-q'));
  });
  function setHidden(h) {
    hidden = h;
    sugg.style.display = hidden ? 'none' : 'block';
    toggle.textContent = hidden ? t('show') : t('hide');
  }
  toggle.addEventListener('click', function () { setHidden(!hidden); });

  function chip(q) {
    var c = document.createElement('span');
    c.className = 'kc-chip';
    c.setAttribute('data-q', q);
    c.textContent = q;
    return c;
  }
  function addDiv(cls) {
    var div = document.createElement('div');
    div.className = 'kc-m ' + cls;
    msgs.appendChild(div);
    return div;
  }

  window.AddMessage = function (role, html) {
    var div = addDiv(role === 'user' ? 'kc-user' : 'kc-bot');
    if (role === 'user') div.textContent = html; else div.innerHTML = html;
    msgs.scrollTop = msgs.scrollHeight;
    if (role !== 'user' && askedOnce) {
      var m = div.querySelector('[data-mood]');
      var name = m ? m.getAttribute('data-mood') : 'happy';
      var key = name === 'alert' ? 'alert' : name === 'weak' ? 'weak' : 'found';
      mood(name, name === 'alert' ? 6000 : 3000);
      if (name === 'happy') flash('hello', 1100);
      if (name === 'weak') supLink.classList.add('hint');
      speak(bubble(key, name === 'alert'));
    }
  };
  window.SetSuggestions = function (json) {
    var list = [];
    try { list = JSON.parse(json || '[]'); } catch (e) { list = []; }
    sugg.innerHTML = '';
    var loose = document.createElement('div');
    loose.className = 'kc-chips';
    list.forEach(function (item) {
      if (typeof item === 'string') { loose.appendChild(chip(item)); return; }
      if (!item || !item.q) return;
      var title = document.createElement('div');
      title.className = 'kc-grp';
      title.textContent = item.g || '';
      sugg.appendChild(title);
      var row = document.createElement('div');
      row.className = 'kc-chips';
      item.q.forEach(function (q) { row.appendChild(chip(q)); });
      sugg.appendChild(row);
    });
    if (loose.childNodes.length) sugg.appendChild(loose);
  };
  window.SetBusy = function (busy) {
    btn.disabled = !!busy;
    typing.style.display = busy ? 'block' : 'none';
    if (busy) { mood('thinking'); bubble('think'); } else if (kosmo.classList.contains('thinking')) mood('normal');
  };
  window.SetTitle = function (title, subtitle) {
    $('kcT').textContent = title;
    $('kcS').textContent = subtitle;
    lang = /^by /i.test(subtitle || '') ? 'en' : 'es';
    paintTexts();
  };
  window.SetCompact = function (on) {
    compact = !!on;
    if (compact) { shell.classList.add('compact'); $('kcKS').appendChild($('kcKW')); setHidden(true); }
    else { shell.classList.remove('compact'); $('kcSide').appendChild($('kcKW')); }
    paintContext();
  };
  window.SetContext = function (screen, ctx) {
    screenName = screen || '';
    contextText = ctx || '';
    paintContext();
  };
  window.SetVoice = function (allowed) {
    voiceAllowed = !!allowed;
    paintVoice();
  };
  window.SupportResult = function (ok, message) {
    supBtn.disabled = false;
    var div = addDiv('kc-bot');
    div.textContent = message;
    msgs.scrollTop = msgs.scrollHeight;
    if (ok) { supText.value = ''; supPanel.style.display = 'none'; mood('happy', 3000); speak(bubble('supOk')); }
    else { mood('alert', 5000); speak(bubble('supFail', true)); }
  };
  paintTexts();
  Microsoft.Dynamics.NAV.InvokeExtensibilityMethod('ControlReady', []);
})();
