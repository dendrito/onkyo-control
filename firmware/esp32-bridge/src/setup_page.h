#pragma once
// Bridge settings page, served at /setup.
static const char kSetupPage[] PROGMEM = R"HTML(<!doctype html>
<html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Onkyo Bridge setup</title>
<style>
body{font:16px system-ui,sans-serif;max-width:560px;margin:24px auto;padding:0 16px;color:#222}
label{display:block;margin:16px 0 4px;font-weight:600}input,select{width:100%;padding:8px;font-size:16px;box-sizing:border-box}
button{margin-top:20px;padding:10px 18px;font-size:16px}small{color:#666}.ok{color:#080}.box{background:#f4f4f4;padding:12px;border-radius:8px}
</style></head><body>
<h1>Onkyo Bridge</h1>
<p class="box" id="status">Loading…</p>
<form method="post" action="/api/config">
<label>Receiver IP</label>
<input name="receiver" id="receiver" placeholder="leave empty to find it automatically">
<button type="button" onclick="scan()">Find receivers</button> <span id="found"></span>
<label>Spotify input</label>
<select name="spotifyInput" id="spotifyInput">
<option value="">Off</option><option value="10">BD/DVD</option><option value="01">CBL/SAT</option>
<option value="00">STB/DVR</option><option value="02">GAME</option><option value="05">PC</option>
<option value="03">AUX</option><option value="23">TV/CD</option><option value="22">PHONO</option>
</select>
<small>When the Spotify ESP32 starts playing, turn the receiver on and switch to this input.</small>
<label>Trigger GPIO</label>
<input name="triggerPin" id="triggerPin" type="number" min="0" max="39">
<small>Pin wired to the Spotify board's amp pin (default 27). Also connect GND to GND.</small>
<label><input type="checkbox" name="powerOffOnStop" id="powerOffOnStop" style="width:auto"> Put the receiver in standby 10 minutes after Spotify stops</label>
<h2>Alexa &amp; Google Assistant</h2>
<small>Create a free account at sinric.pro, add a device of type <b>Speaker</b> named e.g. "Receiver",
then copy the codes from <i>Credentials</i> and the device's ID here. Saving restarts the bridge.</small>
<label>App Key</label><input name="sinricKey" id="sinricKey" autocomplete="off">
<label>App Secret</label><input name="sinricSecret" id="sinricSecret" type="password" autocomplete="off" placeholder="">
<label>Device ID</label><input name="sinricDevice" id="sinricDevice" autocomplete="off">
<label>Voice volume limit</label><input name="voiceVolumeCap" id="voiceVolumeCap" type="number" min="0" max="100">
<small>"Alexa, set the receiver to 100" will stop at this level.</small>
<button type="submit">Save</button>
</form>
<p><a href="/">Open the remote</a></p>
<script>
async function load(){const c=await (await fetch('/api/config')).json();
receiver.value=c.receiver;spotifyInput.value=c.spotifyInput;triggerPin.value=c.triggerPin;powerOffOnStop.checked=c.powerOffOnStop;
sinricKey.value=c.sinricKey;sinricDevice.value=c.sinricDevice;voiceVolumeCap.value=c.voiceVolumeCap;
sinricSecret.placeholder=c.sinricSecretSet?'saved (leave empty to keep)':'';
status.innerHTML=(c.connected?'<span class=ok>Connected to receiver '+c.connectedTo+'</span>':'Not connected to a receiver yet')+
'<br>Spotify trigger: '+(c.trigger?'playing':'idle')+'<br>Alexa/Google: '+(c.voiceConnected?'<span class=ok>connected</span>':(c.sinricKey?'connecting…':'off'))+(location.search.includes('saved')?'<br><b>Saved.</b>':'');}
async function scan(){found.textContent='Searching…';await fetch('/api/discover');await new Promise(r=>setTimeout(r,2500));const r=await (await fetch('/api/discover')).json();
found.innerHTML=r.length?r.map(x=>'<a href=# onclick="receiver.value=\''+x.host+'\';return false">'+x.model+' '+x.host+'</a>').join(' '):'None found';}
load();
</script></body></html>)HTML";
