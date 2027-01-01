from __future__ import annotations

import json
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

from smbot import webswap

## The web export a local `ci/build/build.sh --web` leaves (its index.js patched since this change).
EXPORTED: Path = Path(__file__).resolve().parents[2] / "build" / "web" / "index.js"

## Godot 4.7.2's `class Sample` (the web audio library), what plays a sound as the same file holds it, the rest left out.
SAMPLE = (
    "class Sample{static getSample(id){if(!GodotAudio.samples.has(id)){throw new ReferenceError(`Could not find sample "
    "\"${id}\"`)}return GodotAudio.samples.get(id)}static create(params,options={}){const sample=new GodotAudio.Sample("
    "params,options);GodotAudio.samples.set(params.id,sample);return sample}static delete(id){GodotAudio.samples.delete(id)}"
    "constructor(params,options={}){this.id=params.id;this._audioBuffer=null;this.numberOfChannels=options.numberOfChannels??2;"
    "this.setAudioBuffer(params.audioBuffer)}getAudioBuffer(){return this._duplicateAudioBuffer()}setAudioBuffer(val){"
    "this._audioBuffer=val}clear(){this.setAudioBuffer(null);GodotAudio.Sample.delete(this.id)}_duplicateAudioBuffer(){"
    "if(this._audioBuffer==null){throw new Error(\"couldn't duplicate a null audioBuffer\")}const channels=new Array("
    "this._audioBuffer.numberOfChannels);for(let i=0;i<this._audioBuffer.numberOfChannels;i++){const channel=new Float32Array("
    "this._audioBuffer.getChannelData(i));channels[i]=channel}const buffer=GodotAudio.ctx.createBuffer(this.numberOfChannels,"
    "this._audioBuffer.length,this._audioBuffer.sampleRate);for(let i=0;i<channels.length;i++){buffer.copyToChannel("
    "channels[i],i,0)}return buffer}}")

## The glue around the ask as Emscripten 4.0.20 writes it (Godot 4.7.2's web_release.zip).
GLUE = ("GodotAudio.Sample=" + SAMPLE + ";if(!canvas){return 0}" + webswap.OFFSCREEN_ASK +
        "var contextHandle=GL.createContext(canvas,contextAttributes);return contextHandle};")


class WebSwapTest(unittest.TestCase):
    def test_the_offscreen_back_buffer_is_no_longer_asked_for(self) -> None:
        out = webswap.patch(GLUE)
        self.assertNotIn("renderViaOffscreenBackBuffer=true", out)
        self.assertIn("{return 0}contextAttributes.explicitSwapControl=false;var contextHandle=", out)

    def test_glue_without_the_ask_fails(self) -> None:
        with self.assertRaises(ValueError):
            webswap.patch("var contextHandle=GL.createContext(canvas,contextAttributes);")

    def test_a_patched_glue_is_not_patched_twice(self) -> None:
        with self.assertRaises(ValueError):
            webswap.patch(webswap.patch(GLUE))

    def test_glue_asking_twice_fails(self) -> None:
        with self.assertRaises(ValueError):
            webswap.patch(GLUE + GLUE)

    def test_glue_without_the_samples_copy_or_with_two_fails(self) -> None:
        with self.assertRaisesRegex(ValueError, "COPIED_SAMPLES"):
            webswap.patch(GLUE.replace(webswap.COPIED_SAMPLES, ""))
        with self.assertRaisesRegex(ValueError, "COPIED_SAMPLES"):
            webswap.patch(GLUE + webswap.COPIED_SAMPLES)

    @unittest.skipUnless(shutil.which("node"), "no node to run the glue's class")
    def test_a_sound_plays_from_its_own_samples(self) -> None:
        script = """
class Buffer{constructor(c,l,r){this.numberOfChannels=c;this.length=l;this.sampleRate=r;this.data=[...Array(c)].map(()=>new Float32Array(l))}
getChannelData(i){return this.data[i]}copyToChannel(from,i,at){this.data[i].set(from,at)}}
let made=0;const GodotAudio={samples:new Map,ctx:{createBuffer:(c,l,r)=>{made++;return new Buffer(c,l,r)}}};
GodotAudio.Sample=SAMPLE;const out={};
const a=new Buffer(2,4,48000);a.copyToChannel([1,2,3,4],0,0);
GodotAudio.Sample.create({id:"a",audioBuffer:a},{numberOfChannels:2});
const one=GodotAudio.Sample.getSample("a").getAudioBuffer(),two=GodotAudio.Sample.getSample("a").getAudioBuffer();
out.shared=one===a&&two===a&&made===0;
GodotAudio.Sample.getSample("a").clear();out.kept=[...one.getChannelData(0)];
const b=new Buffer(2,4,48000);b.copyToChannel([5,6,7,8],0,0);
GodotAudio.Sample.create({id:"a",audioBuffer:b},{numberOfChannels:2});
out.changed=[...GodotAudio.Sample.getSample("a").getAudioBuffer().getChannelData(0)];out.still=[...one.getChannelData(0)];
const mono=new Buffer(1,4,48000);mono.copyToChannel([9,9,9,9],0,0);
const wide=GodotAudio.Sample.create({id:"m",audioBuffer:mono},{numberOfChannels:2}).getAudioBuffer();
out.wide=[wide!==mono,wide.numberOfChannels,wide.getChannelData(0)[3],wide.getChannelData(1)[3]];
const gone=GodotAudio.Sample.getSample("m");gone.clear();try{gone.getAudioBuffer();out.freed="none"}catch(e){out.freed=e.message}
console.log(JSON.stringify(out));
""".replace("SAMPLE;", webswap.share_samples(SAMPLE) + ";", 1)
        ran = subprocess.run(["node", "-e", script], capture_output=True, text=True, timeout=30, check=False)
        self.assertEqual(ran.returncode, 0, ran.stderr)
        out = json.loads(ran.stdout)
        self.assertTrue(out["shared"], "every play is handed the one buffer, none made")
        self.assertEqual(out["kept"], [1, 2, 3, 4], "a sound that plays keeps its samples as its stream is freed")
        self.assertEqual(out["changed"], [5, 6, 7, 8], "a stream registered again plays its new samples")
        self.assertEqual(out["still"], [1, 2, 3, 4], "and leaves the old ones to what plays them")
        self.assertEqual(out["wide"], [True, 2, 9, 0], "one of other channels is still copied into those asked for")
        self.assertIn("null audioBuffer", out["freed"], "a freed one raises as it did")

    def test_main_patches_the_file_in_place_and_fails_on_an_unknown_one(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            js = Path(folder) / "index.js"
            js.write_text(GLUE)
            self.assertEqual(webswap.main([str(js)]), 0)
            self.assertIn(webswap.IMPLICIT_SWAP, js.read_text())
            self.assertIn(webswap.SHARED_SAMPLES, js.read_text())
            self.assertEqual(webswap.main([str(js)]), 1)
            self.assertEqual(js.read_text(), webswap.patch(GLUE))  # a miss leaves the file as it was
        self.assertEqual(webswap.main([]), 2)

    @unittest.skipUnless(EXPORTED.is_file(), "no web export in build/web (ci/build/build.sh --web)")
    def test_the_real_exported_glue_is_patched_once(self) -> None:
        # The ask as Godot's pinned templates write it, not this module's own copy of it.
        source = EXPORTED.read_text(encoding="utf-8")
        if webswap.IMPLICIT_SWAP in source or webswap.SHARED_SAMPLES in source:
            self.skipTest("build/web/index.js is already patched")
        out = webswap.patch(source)
        self.assertNotIn("renderViaOffscreenBackBuffer=true}var contextHandle", out)
        self.assertNotIn(webswap.COPIED_SAMPLES, out)


if __name__ == "__main__":
    unittest.main()
