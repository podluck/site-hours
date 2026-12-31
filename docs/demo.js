'use strict';
// An in-memory example. No website data is sent anywhere or stored on disk.
const $ = selector => document.querySelector(selector);
const groups = ['Work hours','Off hours','Always'];
const sample = {days:[true,true,true,true,true,false,false], from:'09:00', to:'17:00',
  lists:[['news.example.org','games.example.org'],['mail.example.org'],['social.example.org']]};
let selected = 0, state, saved;
const input = $('.add input'), addButton = $('.add button');
const message = text => $('#status').textContent = text;
function button(label, action) {
  const b = document.createElement('button');
  b.type = 'button';
  b.textContent = label;
  b.addEventListener('click',action);
  return b;
}
function icon(name) {
  const s = document.createElementNS('http://www.w3.org/2000/svg','svg');
  const use = document.createElementNS(s.namespaceURI,'use');
  use.setAttribute('href','#'+name);
  s.setAttribute('aria-hidden','true');
  s.append(use);
  return s;
}
function changed() {
  const dirty = JSON.stringify(state) !== JSON.stringify(saved) || input.value.trim().length;
  message(dirty ? 'Unsaved demo' : 'Sample schedule');
}
function draw() {
  $('.week').querySelectorAll('button').forEach((el,i) => el.setAttribute('aria-pressed',state.days[i]));
  $('.tabs').querySelectorAll('button').forEach((el,i) => {
    el.setAttribute('aria-pressed',i===selected);
    el.querySelector('span').textContent = state.lists[i].length;
  });
  const sites = $('#sites');
  sites.replaceChildren();
  sites.scrollTop = 0;
  state.lists[selected].forEach((site,index) => {
    const row = document.createElement('li');
    const label = document.createElement('span');
    label.textContent = site;
    label.title = site;
    const move = button('•••', () => {
      const picker = document.createElement('select');
      picker.setAttribute('aria-label','Move '+site+' to');
      picker.add(new Option('Move to…',''));
      groups.forEach((g,i) => {if (i !== selected) picker.add(new Option(g,String(i)))});
      picker.onchange = () => {
        if (picker.value==='') return;
        const to = Number(picker.value);
        state.lists[selected].splice(index,1);
        state.lists[to].unshift(site);
        draw();
        message('Moved to '+groups[to]);
      };
      picker.onblur = () => picker.replaceWith(move);
      move.replaceWith(picker);
      picker.focus();
      try { picker.showPicker(); } catch { /* The regular select is still available. */ }
    });
    move.title='Move '+site;
    move.setAttribute('aria-label',move.title);
    const remove = button('', () => {
      state.lists[selected].splice(index,1);
      draw();
      changed();
    });
    remove.title='Remove '+site;
    remove.setAttribute('aria-label',remove.title);
    remove.append(icon('x'));
    row.append(icon('globe'),label,move,remove);
    sites.append(row);
  });
}
function add() {
  const raw = input.value.trim();
  if (!raw) return true;
  try {
    const url = new URL(raw.includes('://') ? raw : 'https://'+raw);
    if (!['https:','http:'].includes(url.protocol) || url.username || url.password) throw Error();
    const host = url.hostname.replace(/^www\./,'').replace(/\.$/,'');
    if (!/^(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z][a-z0-9-]{0,61}[a-z0-9]$/.test(host)) throw Error();
    const i = state.lists.findIndex(sites => sites.includes(host));
    if (i !== -1) { message('Already in '+groups[i]); return false; }
    state.lists[selected].unshift(host);
    input.value = '';
    addButton.hidden = true;
    draw();
    changed();
    return true;
  } catch {
    message('Enter a domain like example.org');
    return false;
  }
}
function reset() {
  state = JSON.parse(JSON.stringify(sample));
  saved = JSON.parse(JSON.stringify(sample));
  input.value = '';
  addButton.hidden = true;
  selected = 0;
  $('#start').value = state.from;
  $('#end').value = state.to;
  draw();
  changed();
}
['Mon','Tue','Wed','Thu','Fri','Sat','Sun'].forEach((day,i) => {
  $('.week').append(button(day,() => {
    state.days[i] = !state.days[i];
    draw();
    changed();
  }));
});
groups.forEach((group,i) => {
  const tab = button(group,() => {
    if (!add()) return;
    selected=i;
    draw();
  });
  tab.append(document.createElement('span'));
  $('.tabs').append(tab);
});
$('#start').oninput = e => { state.from = e.target.value; changed(); };
$('#end').oninput = e => { state.to = e.target.value; changed(); };
input.oninput = () => { addButton.hidden = !input.value.trim(); changed(); };
input.onkeydown = e => { if (e.key === 'Enter') {e.preventDefault(); add();} };
addButton.onclick = add;
$('#reset').onclick = reset;
$('#save').onclick = () => {
  if (!add()) return;
  if (!state.days.includes(true)) return message('Choose a workday');
  if (!state.from || !state.to || state.from === state.to) return message('Choose two different times');
  saved = JSON.parse(JSON.stringify(state));
  message('Saved in this demo');
};
reset();
