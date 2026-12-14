// AUDIO SETUP
(
// Set ke device yang sama untuk input dan output
s.options.device = "Built-in Output"; // atau device yang sama
s.options.device = "Built-in Input"; // Fixed typo
s.options.sampleRate = 44100; // FIXED: Concat2 needs 44100Hz
s.options.numInputBusChannels = 2; // pastikan input channels aktif
s.options.numOutputBusChannels = 2; // pastikan output channels aktif
//s.reboot;
)

s.boot;

s.quit;

// LOAD AUDIO BUFFER - FIXED: Force mono (channel 0 only)
b = Buffer.readChannel(s,"/Users/patrickhartono/Documents/myWork/f2/SC/audio/Fragments of Resonance.wav", channels: 0);

// =====================================================
// SYNTHDEF 1: CONCAT1 - Match Only Amplitude (MODIFIED)
// =====================================================
(
SynthDef(\concat1, {arg bufnum, matchlength=0.01, freeze=0, pan_rate1=0.1, pan_rate2=0.7;
var concat, control, input, pan_pos;
control= SoundIn.ar;
input=PlayBuf.ar(1,bufnum,BufRateScale.kr(bufnum), loop:1);
concat= Concat2.ar(control,input,1.0,1.0,1.0,matchlength,freeze,0.0,1.0,0.0,0.0);
// LFNoise controlled panning
pan_pos = LFNoise1.kr(pan_rate1).range(-1.0, 1.0);
Out.ar(0,Pan2.ar(concat, pan_pos))}).add;


// =====================================================
// SYNTHDEF 2: CONCAT2 - Synthesis Audio In BitBox (MODIFIED)
// =====================================================

SynthDef(\concat2, {arg freeze=0, mousex_min=0.0, mousex_max=0.5, mousey_min1=0.01, mousey_max1=1, mousey_min2=120, mousey_max2=500, pan_rate1=0.1, pan_rate2=0.2;
var concat, control, input, pan_pos;
control= SinOsc.ar(0.5)*Saw.ar(SinOsc.kr(LFNoise0.kr(MouseY.kr(mousey_min1,mousey_max1),3,4.5),0,50,MouseY.kr(mousey_min2,mousey_max2)));
input=SoundIn.ar;
concat= Concat2.ar(control,input,4.0,4.0,4.0,MouseX.kr(mousex_min,mousex_max),freeze,0.5,1.0,0.5,0.0);
// LFNoise controlled panning - different rate from concat1
pan_pos = LFNoise2.kr(pan_rate2).range(-1.0, 1.0);
Out.ar(0,Pan2.ar(concat, pan_pos))}).add;
)


// =====================================================
// DUAL EXECUTION FUNCTION
// =====================================================
(
~start_concat_dual = {
    // Start both synthdefs simultaneously
    a = Synth(\concat1,[\bufnum, b.bufnum]);
    b = Synth(\concat2);

    // Set initial parameters for both
	a.set(\freeze, 0);        // 0=collect new, 1=freeze database
    a.set(\matchlength, 0.01); // 0.001-0.1 (grain size)
    b.set(\freeze, 0);        // 0=collect new, 1=freeze database

    "Both CONCAT1 and CONCAT2 started simultaneously!".postln;
};



// =====================================================
// DUAL CONTROL FUNCTIONS
// =====================================================

// Freeze both simultaneously
~freeze_both = { |freeze_state=1|
    a.set(\freeze, freeze_state);
    b.set(\freeze, freeze_state);
    ("Both synths freeze set to: " ++ freeze_state).postln;
};

// Unfreeze both simultaneously
~unfreeze_both = {
    a.set(\freeze, 0);
    b.set(\freeze, 0);
    "Both synths unfrozen!".postln;
};

// Stop both simultaneously
~stop_both = {
    a.free;
    b.free;
    "Both synths stopped!".postln;
};

// Set panning rates for both
~set_pan_rates = { |rate1=0.3, rate2=0.5|
    a.set(\pan_rate1, rate1);
    b.set(\pan_rate2, rate2);
    ("Pan rates set - CONCAT1: " ++ rate1 ++ ", CONCAT2: " ++ rate2).postln;
};
)


// START BOTH SYNTHS SIMULTANEOUSLY
~start_concat_dual.value;

// CONTROL BOTH SIMULTANEOUSLY
// ~freeze_both.value(1);     // Freeze both databases
// ~unfreeze_both.value;      // Unfreeze both databases
~stop_both.value;          // Stop both synths


// =====================================================
// SYNTHDEF 3: CONCAT3 - Granulator (NEW)
// =====================================================
(
SynthDef(\concat3, {arg bufnum, freeze=0, mousex_min=0.01, mousex_max=0.1, mousey_min1=0.01, mousey_max1=1, mousey_min2=12, mousey_max2=100;
var concat, control, input;
control= Saw.ar(SinOsc.kr(LFNoise0.kr(MouseY.kr(mousey_min1,mousey_max1),3,4.5),0,10,MouseY.kr(mousey_min2,mousey_max2)));
input=PlayBuf.ar(1,bufnum,BufRateScale.kr(bufnum), loop:1);
concat= Concat2.ar(control,input,2.0,2.0,2.0,MouseX.kr(mousex_min,mousex_max),freeze,MouseY.kr(0.0,1.0),1.0,0.5);
Out.ar(0,Pan2.ar(concat,0.0))}).add;
)

// CONTROL FOR CONCAT3
c = Synth(\concat3,[\bufnum, b.bufnum]);
c.set(\freeze, 0);        // 0=collect new, 1=freeze database
// Optional: customize mouse ranges
// c.set(\mousex_min, 0.005, \mousex_max, 0.2);
// c.set(\mousey_min2, 20, \mousey_max2, 200);

