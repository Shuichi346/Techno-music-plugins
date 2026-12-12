#import "Editor.h"
#include "Export.h"

#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

#include <algorithm>
#include <cmath>
#include <numbers>
#include <optional>

using namespace acid;

namespace {

constexpr int lime = 0xc3fa55, orange = 0xff9665, aqua = 0x62ddda;
constexpr int text = 0xf0f1ed, muted = 0xa0a7ab, dim = 0x717980;
constexpr int base = 0x101214, panel = 0x1c1f22, key = 0x303539, ink = 0x121610;

NSColor* color(int rgb) {
    return [NSColor colorWithSRGBRed:((rgb >> 16) & 255) / 255. green:((rgb >> 8) & 255) / 255.
                               blue:(rgb & 255) / 255. alpha:1];
}
NSRect rect(double x, double y, double w, double h) { return NSMakeRect(x, y, w, h); }
NSPoint point(double x, double y) { return NSMakePoint(x, y); }
void fill(NSRect r, int rgb, double radius = 0) {
    [color(rgb) setFill];
    if (radius > 0)
        [[NSBezierPath bezierPathWithRoundedRect:r xRadius:radius yRadius:radius] fill];
    else
        NSRectFill(r);
}
void stroke(NSRect r, int rgb, double radius = 4) {
    [color(rgb) setStroke];
    [[NSBezierPath bezierPathWithRoundedRect:NSInsetRect(r, .5, .5) xRadius:radius yRadius:radius] stroke];
}
void line(NSPoint a, NSPoint b, int rgb, double weight = 1) {
    NSBezierPath* path = [NSBezierPath bezierPath];
    path.lineWidth = weight;
    path.lineCapStyle = NSLineCapStyleRound;
    [path moveToPoint:a];
    [path lineToPoint:b];
    [color(rgb) setStroke];
    [path stroke];
}
NSString* str(const char* value) { return [NSString stringWithUTF8String:value] ?: @"Sample"; }
void label(NSString* value, NSRect r, int rgb, double size = 11, bool center = true,
           bool mono = false, NSFontWeight weight = NSFontWeightSemibold) {
    NSFont* font = mono ? [NSFont monospacedSystemFontOfSize:size weight:weight]
                        : [NSFont systemFontOfSize:size weight:weight];
    NSDictionary* attrs = @{NSFontAttributeName:font, NSForegroundColorAttributeName:color(rgb)};
    NSSize s = [value sizeWithAttributes:attrs];
    double x = center ? NSMidX(r) - s.width / 2 : r.origin.x;
    [value drawAtPoint:point(std::round(x), std::round(NSMidY(r) - s.height / 2)) withAttributes:attrs];
}
void button(NSString* title, NSRect r, int active = 0, bool enabled = true) {
    fill(r, active ?: key, 5);
    if (!active)
        stroke(r, 0x3b4043);
    label(title, r, !enabled ? dim : active ? ink : text, 11);
}
NSString* pitchName(int note) {
    constexpr const char* names[] = {"C","C♯","D","D♯","E","F","F♯","G","G♯","A","A♯","B"};
    return [NSString stringWithFormat:@"%@%d", str(names[note % 12]), note / 12 - 1];
}
NSString* bankName(int bank) { return [NSString stringWithFormat:@"%c", 'A' + bank]; }
NSRect cell(int row, int i) {
    int x = 154 + i * 58 + 6 * (i / 4);
    if (row == 0) return rect(x, 277, 54, 28);
    if (row == 1 || row == 2) return rect(x, 309 + (row - 1) * 18, 54, 14);
    return rect(x, 350 + (row - 3) * 24, 54, 20);
}
NSRect trackLabel(int row) {
    auto r = cell(row, 0);
    return rect(27, r.origin.y, 88, r.size.height);
}
NSRect muteRect(int row) {
    return rect(120, NSMidY(cell(row, 0)) - 9, 21, 18);
}
NSRect sceneRect(int index) { return rect(154 + 59 * index, 676, 55, 36); }
NSRect bankRect(int bank) { return rect(154 + bank * 49, 220, 44, 27); }
NSRect modeRect(int mode) { return rect(472 + 64 * mode, 18, 60, 30); }
NSRect actionRect(int index) { return rect(708 + 79 * index, 220, 74, 27); }
const NSRect playRect = rect(350, 16, 106, 34), bpmRect = rect(249, 16, 92, 34);
const NSRect waveRect = rect(327, 84, 103, 22), loadRect = rect(31, 613, 87, 25);
const NSRect reverseRect = rect(629, 604, 69, 30), exportRect = rect(963, 16, 139, 34);
const NSRect kitPage = rect(550, 220, 75, 27), percPage = rect(630, 220, 67, 27);
const NSRect followRect = rect(31, 251, 82, 19);
const NSRect sampleRect = rect(154, 593, 460, 52);

NSRect knobRect(int id) {
    if (id <= BassLevel) return rect(28 + 59 * id, 111, 58, 93);
    if (id <= DrumLevel) return rect(463 + 59 * (id - KickTune), 111, 58, 93);
    if (id <= SampleLevel) return rect(709 + 97 * (id - Start), 589, 96, 60);
    return rect(780 + 63 * (id - Swing), 111, 62, 93);
}

void arc(double x, double y, double radius, double amount, int rgb, double thickness) {
    NSBezierPath* path = [NSBezierPath bezierPath];
    path.lineWidth = thickness;
    path.lineCapStyle = NSLineCapStyleRound;
    [path appendBezierPathWithArcWithCenter:point(x,y) radius:radius
                                 startAngle:135 endAngle:135 + amount * 270 clockwise:NO];
    [color(rgb) setStroke];
    [path stroke];
}
void dial(int id, float value, int tint, bool moving) {
    auto r = knobRect(id);
    const bool small = id >= Start && id <= SampleLevel;
    const double x = small ? NSMinX(r) + 23 : NSMidX(r);
    const double y = small ? NSMidY(r) : NSMinY(r) + 30;
    const double radius = small ? 14 : 19;
    arc(x, y, radius + 4, 1, 0x454b4e, 2.5);
    if (value > .002)
        arc(x, y, radius + 4, value, tint, 2.5);
    auto circle = rect(x - radius, y - radius, radius * 2, radius * 2);
    [color(0x090a0b) setFill];
    [[NSBezierPath bezierPathWithOvalInRect:NSOffsetRect(circle, 0, 2)] fill];
    NSGradient* bevel = [[NSGradient alloc] initWithStartingColor:color(0x62686a) endingColor:color(0x24282c)];
    [bevel drawInBezierPath:[NSBezierPath bezierPathWithOvalInRect:circle] angle:90];
    [color(0x292d31) setFill];
    [[NSBezierPath bezierPathWithOvalInRect:NSInsetRect(circle, 1.4, 1.4)] fill];
    const double a = (.75 + 1.5 * value) * std::numbers::pi;
    auto radial = [&](double distance) { return point(x + std::cos(a) * distance, y + std::sin(a) * distance); };
    line(radial(radius * .36), radial(radius - 2), moving ? tint : text, 2.3);
    NSString* amount = id == Tune ? [NSString stringWithFormat:@"%+.1f", (value - .5) * 48]
                                  : [NSString stringWithFormat:@"%.0f", value * 100];
    auto title = small ? rect(x + 19, y - 16, 49, 14) : rect(NSMinX(r), y + 25, r.size.width, 15);
    label(str(controls[id].label), title, moving ? tint : muted, small ? 9 : 10);
    label(amount, NSOffsetRect(title, 0, 16), moving ? tint : text, 11, true, true);
}

void module(NSRect r, NSString* name, int tint) {
    fill(r, panel, 8);
    stroke(r, 0x2c3034, 8);
    fill(rect(r.origin.x + 14, r.origin.y + 14, 4, 13), tint, 1);
    label(name, rect(r.origin.x + 26, r.origin.y + 8, 167, 25), text, 13, false, false, NSFontWeightBold);
}

struct CellHit { int row = -1, column = -1; };
CellHit gridHit(NSPoint where) {
    for (int row = 0; row < 12; ++row)
        for (int i = 0; i < steps; ++i)
            if (NSPointInRect(where, cell(row, i)))
                return {row, i};
    return {};
}
int trackFor(int row, bool percussion) {
    if (row < 3) return 0;
    if (row == 11) return tracks - 1;
    return row - 2 + (percussion ? 8 : 0);
}
uint8_t& field(acid::Pattern& p, CellHit hit, bool percussion) {
    if (hit.row == 0) return p.notes[hit.column];
    if (hit.row == 1) return p.accents[hit.column];
    if (hit.row == 2) return p.slides[hit.column];
    return p.hits[trackFor(hit.row, percussion) - 1][hit.column];
}

} // namespace

@implementation ACIDCircuitPanel {
    Instrument* instrument;
    BOOL standalone;
    NSTimer* timer;
    NSTrackingArea* tracking;
    NSString* hint;
    NSString* notice;
    NSDate* noticeUntil;
    int knob;
    float initial;
    NSPoint origin;
    CellHit drag;
    uint8_t paint, startingPitch;
    int editBank, displayBank, drumLevel;
    bool percussion, follow;
    Values lastParams;
    int lastStep, lastTempo, lastMeter;
    bool lastPreview;
    Sequence lastSequence;
    bool pitchMoved, exporting;
    std::optional<acid::Pattern> clipboard;
    struct Undo {
        Sequence sequence;
        std::optional<Values> controls = std::nullopt;
    };
    std::optional<Undo> undo;
    uint64_t revision;
    const Sample* displayedSample;
    std::array<float, 144> waveform;
}

+ (dispatch_group_t)exports {
    static dispatch_group_t group = dispatch_group_create();
    return group;
}

- (instancetype)initWithInstrument:(Instrument*)owner standalone:(BOOL)isStandalone {
    if ((self = [super initWithFrame:rect(0, 0, editorWidth, editorHeight)])) {
        standalone = isStandalone;
        instrument = owner;
        revision = owner->project.revision;
        follow = true;
        displayBank = owner->project.sequence.selected;
        lastMeter = -1;
        knob = -1;
        __weak ACIDCircuitPanel* weakSelf = self;
        timer = [NSTimer scheduledTimerWithTimeInterval:1./24 repeats:YES block:^(NSTimer*) {
            ACIDCircuitPanel* panelView = weakSelf;
            if (panelView)
                [panelView refresh];
        }];
    }
    return self;
}
- (void)refresh {
    if (!instrument) return;
    if (revision != instrument->project.revision) {
        revision = instrument->project.revision;
        undo.reset();
        drag = {};
    }
    if (notice && noticeUntil.timeIntervalSinceNow < 0) {
        notice = nil;
        [self setNeedsDisplay:YES];
    }
    const int step = instrument->playingStep.load();
    const int tempo = instrument->hostTempo.load();
    const int meter = int(instrument->peak.load() * 100);
    const bool preview = instrument->previewing.load();
    const Values params = instrument->values();
    const auto& seq = instrument->project.sequence;
    if (lastStep != step || lastTempo != tempo || lastMeter != meter || lastPreview != preview
        || lastParams != params || lastSequence != seq || displayedSample != instrument->project.sample.get()) {
        lastStep = step;
        lastTempo = tempo;
        lastMeter = meter;
        lastPreview = preview;
        lastParams = params;
        lastSequence = seq;
        [self setNeedsDisplay:YES];
    }
}
- (void)detach {
    [timer invalidate];
    if (instrument && knob >= 0) instrument->endEdit(knob);
    if (instrument) instrument->previewing = false;
    instrument = nullptr;
}
- (BOOL)isEditing {
    return knob >= 0 || drumLevel > 0 || drag.row >= 0 || self.window.attachedSheet != nil;
}
- (void)rememberSequence:(const Sequence&)sequence controls:(const Values&)params {
    // One external edit can change both notes and knobs, even across a reset.
    revision = instrument->project.revision;
    undo = Undo{sequence, params};
    [self setNeedsDisplay:YES];
}
- (BOOL)isFlipped { return YES; }
- (BOOL)isOpaque { return YES; }
- (BOOL)acceptsFirstMouse:(NSEvent*)event { return YES; }
- (void)updateTrackingAreas {
    [super updateTrackingAreas];
    if (tracking) [self removeTrackingArea:tracking];
    tracking = [[NSTrackingArea alloc] initWithRect:self.bounds options:NSTrackingMouseMoved |
        NSTrackingMouseEnteredAndExited | NSTrackingActiveAlways | NSTrackingInVisibleRect owner:self userInfo:nil];
    [self addTrackingArea:tracking];
}
- (void)message:(NSString*)message {
    notice = message;
    noticeUntil = [NSDate dateWithTimeIntervalSinceNow:5];
    [self setNeedsDisplay:YES];
}
- (void)drawHeader:(const Values&)p sequence:(const Sequence&)seq playhead:(int)step {
    // Three ascending traces form the instrument's mark.
    for (int i = 0; i < 3; ++i)
        line(point(22 + i * 10, 44), point(33 + i * 10, 22), lime, 5.5);
    label(@"ACID CIRCUIT", rect(69, 15, 180, 36), text, 22, false, false, NSFontWeightHeavy);
    const int bpm = instrument->hostTempo.load();
    const bool playing = instrument->previewing.load();
    fill(bpmRect, panel, 5);
    label([NSString stringWithFormat:@"%d", bpm ?: previewBpm(p)], rect(255, 17, 48, 32), lime, 19, true, true);
    label(bpm ? @"HOST" : @"BPM", rect(301, 17, 35, 32), muted, 10);
    button(bpm ? @"SYNC" : playing ? @"STOP" : standalone ? @"PLAY" : @"PREVIEW", playRect, bpm || playing ? lime : 0);
    for (int i = 0; i < 3; ++i)
        button(@[@"LOOP", @"SONG", @"MIDI"][i], modeRect(i), seq.mode == i ? lime : 0);
    fill(rect(680, 17, 141, 32), panel, 4);
    label(@"BAR", rect(686, 17, 30, 32), muted, 10);
    label([NSString stringWithFormat:@"%03d", step < 0 ? 1 : step / 16 + 1], rect(716, 17, 41, 32), text, 16, true, true);
    label([NSString stringWithFormat:@"· %02d", step < 0 ? 1 : step % 16 + 1], rect(758, 17, 52, 32), lime, 16, true, true);
    float peak = instrument->peak.load();
    for (int i = 0; i < 18; ++i)
        fill(rect(838 + 6 * i, 26, 4, 14), peak > std::pow(10.f, (i - 17) * .09f) ? (i > 14 ? orange : lime) : key, 1);
    button(exporting ? @"RENDERING…" : @"EXPORT WAV  ↗", exportRect, text, !exporting);
}
- (void)drawRack:(const Values&)p {
    module(rect(18, 74, 427, 134), @"BASS SYNTH", lime);
    module(rect(453, 74, 308, 134), @"DRUM MACHINE", orange);
    module(rect(769, 74, 333, 134), @"MIX  /  FX", text);
    label(@"16 VOICES", rect(676, 83, 78, 24), orange, 10, true, true);
    label(@"3/16  DELAY", rect(997, 83, 94, 24), muted, 10, true, true);
    button(@"SAW", rect(327, 84, 49, 22), p[Square] < .5 ? lime : 0);
    button(@"SQR", rect(381, 84, 49, 22), p[Square] >= .5 ? lime : 0);
    for (int i = 0; i <= Volume; ++i) {
        int tint = i <= BassLevel ? lime : i <= DrumLevel ? orange : i <= SampleLevel ? aqua : text;
        if (i < Start || i > SampleLevel) dial(i, p[i], tint, knob == i);
    }
}
- (void)drawGrid:(const Sequence&)seq playhead:(int)step activeBank:(int)active {
    label(@"PATTERN", rect(31, 220, 105, 27), text, 12, false, false, NSFontWeightBold);
    if (drag.row < 0)
        displayBank = follow && seq.mode == Song && active >= 0 ? active : seq.selected;
    button(@"FOLLOW", followRect, follow && seq.mode == Song ? 0x9ec960 : 0, seq.mode == Song);
    for (int i = 0; i < banks; ++i) {
        button(bankName(i), bankRect(i), i == displayBank ? lime : 0);
        if (i == active) fill(rect(161 + i * 49, 249, 30, 2), lime, 1);
    }
    button(@"DRUMS", kitPage, percussion ? 0 : orange);
    button(@"PERC", percPage, percussion ? orange : 0);
    for (int i = 0; i < 5; ++i)
        button(@[@"NEW BASS", @"COPY", @"PASTE", @"CLEAR", @"UNDO"][i], actionRect(i),
               0, (i != 2 || clipboard.has_value()) && (i != 4 || undo.has_value()));

    auto& pattern = seq.patterns[displayBank];
    int cursor = active == displayBank && step >= 0 ? step % 16 : -1;
    for (int i = 0; i < steps; ++i) {
        auto r = cell(0, i);
        if (i == cursor) fill(rect(NSMinX(r) - 2, 254, 58, 313), 0x36432c, 5);
        label([NSString stringWithFormat:@"%02d", i + 1], rect(NSMinX(r), 253, 54, 21),
              i == cursor ? lime : i % 4 ? dim : text, 11, true, true);
    }
    for (int row = 0; row < 12; ++row) {
        int track = trackFor(row, percussion);
        int tint = row < 3 ? lime : row == 11 ? aqua : orange;
        bool silent = seq.mute[track];
        if (row == 1 || row == 2) {
            label(row == 1 ? @"ACCENT" : @"SLIDE", NSOffsetRect(trackLabel(row), 17, 0), muted, 10, false);
        } else {
            label(str(trackNames[track]), trackLabel(row), silent ? dim : tint, 11, false);
            if (row >= 3 && row <= 10) {
                auto r = trackLabel(row);
                fill(rect(NSMinX(r), NSMaxY(r) - 1, 81, 1), key);
                fill(rect(NSMinX(r), NSMaxY(r) - 1, seq.levels[track - 1] * .81, 1), silent ? dim : 0xb67352);
            }
            button(@"M", muteRect(row), silent ? orange : 0);
        }
        for (int i = 0; i < steps; ++i) {
            auto r = cell(row, i);
            int value = row == 0 ? pattern.notes[i] : row == 1 ? pattern.accents[i]
                      : row == 2 ? pattern.slides[i] : pattern.hits[track - 1][i];
            const int off = i % 4 ? 0x24282b : 0x303438;
            int on = row == 1 ? 0x9ec960 : row == 2 ? 0x85b653 : tint;
            fill(r, value ? (silent ? 0x52575a : on) : off, 4);
            if (i == cursor) stroke(r, value ? text : 0x95b674);
            if (row == 0 && value)
                label(pitchName(value), r, ink, 12, true, true, NSFontWeightBold);
            if (row >= 3 && value == 2)
                fill(rect(NSMidX(r) - 10, NSMidY(r) - 1.5, 20, 3), 0x592f21, 1.5);
            if (row == 2 && value)
                label(@"→", r, ink, 13);
        }
    }
}

- (void)drawSample:(const Values&)p {
    fill(rect(18, 583, 1084, 72), panel, 7);
    label(@"SAMPLER", rect(32, 588, 106, 25), aqua, 12, false, false, NSFontWeightBold);
    button(@"LOAD…", loadRect);
    fill(sampleRect, base, 4);
    const Sample& sample = *instrument->project.sample;
    if (displayedSample != &sample) {
        displayedSample = &sample;
        waveform.fill(0);
        for (size_t i = 0; i < sample.left.size(); ++i) {
            auto& peak = waveform[i * waveform.size() / sample.left.size()];
            peak = std::max({peak, std::abs(sample.left[i]), std::abs(sample.right[i])});
        }
    }
    [NSGraphicsContext saveGraphicsState];
    NSRectClip(rect(161, 595, 440, 19));
    label(str(sample.name.c_str()), rect(164, 595, 439, 19), text, 11, false, true);
    [NSGraphicsContext restoreGraphicsState];
    for (size_t i = 0; i < waveform.size(); ++i) {
        const float h = std::max(.65f, 13 * waveform[i]);
        fill(rect(169 + 3 * i, 627 - h, 2, h * 2), aqua);
    }
    const float offset = p[Reverse] >= .5 ? 1 - p[Start] : p[Start];
    fill(rect(168 + std::round(offset * 432), 614, 2, 26), text);
    button(@"REVERSE", reverseRect, p[Reverse] >= .5 ? aqua : 0);
    for (int i = Start; i <= SampleLevel; ++i) dial(i, p[i], aqua, knob == i);
}
- (void)drawRect:(NSRect)dirty {
    fill(self.bounds, base);
    if (!instrument) return;
    auto p = instrument->values();
    auto& seq = instrument->project.sequence;
    const int step = instrument->playingStep.load();
    const int scene = step < 0 || seq.mode != Song ? -1 : seq.sceneAt(step / steps);
    const int active = scene >= 0 ? seq.scenes[scene].bank : step >= 0 ? seq.selected : -1;
    [self drawHeader:p sequence:seq playhead:step];
    [self drawRack:p];
    [self drawGrid:seq playhead:step activeBank:active];
    [self drawSample:p];
    label(@"SONG", rect(31, 671, 110, 22), text, 12, false, false, NSFontWeightBold);
    label([NSString stringWithFormat:@"%d BARS", seq.length()], rect(31, 692, 110, 20), muted, 11, false, true);
    for (int i = 0; i < slots; ++i) {
        const Scene entry = seq.scenes[i];
        NSRect r = sceneRect(i);
        fill(r, scene == i ? lime : panel, 5);
        stroke(r, scene == i ? lime : 0x363a3e);
        label(entry.bars ? bankName(entry.bank) : @"–", rect(NSMinX(r) + 4, 676, 22, 36),
              scene == i ? ink : text, 13, true, true);
        label([NSString stringWithFormat:@"×%d", entry.bars], rect(NSMinX(r) + 24, 676, 28, 36),
              scene == i ? ink : muted, 11, true, true);
    }
    fill(rect(20, 725, 1080, 1), key);
    label(notice ?: hint ?: @"Click steps to toggle   ·   Drag bass notes vertically to tune   ·   Shift-click for accents",
          rect(28, 726, 900, 27), notice ? lime : muted, 11, false);
    label(@"ACID CIRCUIT   /   1.0", rect(930, 726, 166, 27), dim, 10, true, true);
}

- (void)mouseExited:(NSEvent*)event { hint = nil; [self setNeedsDisplay:YES]; }
- (void)mouseMoved:(NSEvent*)event {
    NSPoint pt = [self convertPoint:event.locationInWindow fromView:nil];
    hint = nil;
    [self setNeedsDisplay:YES];
    if (NSPointInRect(pt, followRect)) hint = @"Follow the current song pattern during playback. Select a bank to pin the editor.";
    else if (NSPointInRect(pt, kitPage) || NSPointInRect(pt, percPage)) hint = @"Switch between two sets of eight drum tracks. Both sets play together.";
    else if (pt.y > 663) hint = @"Click a song slot to select its pattern and number of bars. Skip removes the slot from playback.";
    else if (NSPointInRect(pt, sampleRect)) hint = @"Click the waveform to audition the sample. Option-click to restore Orbit Am.";
    else if (NSPointInRect(pt, loadRect)) hint = @"Import a mono or stereo WAV or AIFF. Maximum 1,440,000 frames.";
    else if (NSPointInRect(pt, exportRect)) hint = @"Render the entire song at the preview tempo, including all pattern edits and mutes.";
    else if (NSPointInRect(pt, bpmRect)) hint = standalone
        ? @"Drag vertically to set playback and WAV tempo. Double-click to reset to 138 BPM."
        : @"Drag vertically for preview and WAV tempo. The host controls tempo during DAW playback.";
    else if (NSPointInRect(pt, playRect)) hint = standalone
        ? @"Click or press Space to play from the start or stop. In MIDI mode, play notes on your controller."
        : @"Preview with the DAW stopped. For MIDI mode, play notes on your controller.";
    else if (pt.y < 67) hint = @"LOOP repeats the selected pattern. SONG plays the arrangement once. MIDI disables the sequencer.";
    else if (pt.y < 211 || pt.y >= 580) hint = @"Drag vertically to adjust   ·   Shift for precision   ·   Double-click to reset";
    else if (pt.y < 251) hint = @"Select a bank to edit it. NEW BASS generates a line in A minor. UNDO restores the previous sequence edit.";
    else if (pt.x < 147) hint = @"Click a name to audition. Drag a drum name vertically for level. M mutes across all patterns.";
    else if (pt.y < 344) hint = @"Click for note or rest   ·   Drag vertically for pitch   ·   Slide connects to the next note";
    else hint = @"Drag across a row to paint steps   ·   Shift-click or right-click for an accented hit";
}

- (void)singleEdit:(int)idNumber value:(float)value {
    if (undo) undo->controls.reset();
    instrument->beginEdit(idNumber);
    instrument->edit(idNumber, value);
    instrument->endEdit(idNumber);
}

- (void)loadAudio {
    NSOpenPanel* picker = NSOpenPanel.openPanel;
    picker.allowedContentTypes = @[UTTypeWAV, UTTypeAIFF];
    picker.allowsMultipleSelection = NO;
    [picker beginSheetModalForWindow:self.window completionHandler:^(NSModalResponse response) {
        if (response != NSModalResponseOK || !self->instrument) return;
        std::string error;
        auto clip = loadSample(picker.URL.fileSystemRepresentation, error);
        if (clip) {
            self->instrument->project.sample = std::move(clip);
            self->instrument->publish();
            self->instrument->strike = tracks - 1;
        } else {
            [self message:str(error.c_str())];
        }
    }];
}
- (void)exportSong {
    if (exporting) return;
    if (!instrument->project.sequence.length()) {
        [self message:@"Choose at least one song slot before exporting."];
        return;
    }
    NSSavePanel* picker = NSSavePanel.savePanel;
    picker.allowedContentTypes = @[UTTypeWAV];
    picker.nameFieldStringValue = @"Acid Circuit.wav";
    picker.prompt = @"Export";
    picker.message = [NSString stringWithFormat:@"Full song   ·   %d BPM   ·   48 kHz   ·   24-bit stereo",
                      previewBpm(instrument->values())];
    [picker beginSheetModalForWindow:self.window completionHandler:^(NSModalResponse response) {
        if (response != NSModalResponseOK || !self->instrument) return;
        self->exporting = true;
        [self setNeedsDisplay:YES];
        NSURL* url = picker.URL;
        const auto snapshot = self->instrument->project;
        const auto params = self->instrument->values();
        dispatch_group_async(ACIDCircuitPanel.exports, dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            @autoreleasepool {
                auto bytes = renderSong(snapshot.sequence, *snapshot.sample, params);
                NSData* data = [NSData dataWithBytesNoCopy:bytes.data() length:bytes.size() freeWhenDone:NO];
                NSError* error = nil;
                BOOL saved = !bytes.empty() && [data writeToURL:url options:NSDataWritingAtomic error:&error];
                NSString* result = saved ? [@"Saved  " stringByAppendingString:url.lastPathComponent]
                                         : error.localizedDescription ?: @"Export failed.";
                dispatch_async(dispatch_get_main_queue(), ^{
                    self->exporting = false;
                    [self message:result];
                });
            }
        });
    }];
}
- (void)editScene:(int)index {
    Scene entry = instrument->project.sequence.scenes[index];
    NSMenu* menu = [[NSMenu alloc] initWithTitle:@"Song slot"];
    for (int bank = 0; bank < banks; ++bank) {
        auto* item = [menu addItemWithTitle:[@"Pattern " stringByAppendingString:bankName(bank)]
                                     action:@selector(changeScene:) keyEquivalent:@""];
        item.target = self;
        item.tag = index * 100 + bank;
        item.state = bank == entry.bank ? NSControlStateValueOn : NSControlStateValueOff;
    }
    [menu addItem:NSMenuItem.separatorItem];
    for (int bars : {1, 2, 4, 8, 16, 0}) {
        NSString* title = bars == 0 ? @"Skip" : [NSString stringWithFormat:@"%d bar%@", bars, bars == 1 ? @"" : @"s"];
        auto* item = [menu addItemWithTitle:title action:@selector(changeScene:) keyEquivalent:@""];
        item.target = self;
        item.tag = index * 100 + 10 + bars;
        item.state = entry.bars == bars ? NSControlStateValueOn : NSControlStateValueOff;
    }
    [menu popUpMenuPositioningItem:nil atLocation:sceneRect(index).origin inView:self];
}
- (void)changeScene:(NSMenuItem*)item {
    if (!instrument) return;
    auto& seq = instrument->project.sequence;
    undo = Undo{seq};
    auto& entry = seq.scenes[item.tag / 100];
    const int option = item.tag % 100;
    if (option < banks) {
        entry.bank = option;
        if (!entry.bars) entry.bars = 1;
    } else entry.bars = option - 10;
    instrument->publish();
}

- (void)togglePlayback {
    if (!instrument) return;
    if (self.retryAudio && !self.retryAudio()) return;
    if (instrument->hostTempo) [self message:@"Transport follows the DAW while it is playing."];
    else if (instrument->project.sequence.mode == Live)
        [self message:@"MIDI mode is ready. Select LOOP or SONG for sequencer playback."];
    else instrument->previewing = !instrument->previewing.load();
}
- (BOOL)acceptsFirstResponder { return standalone; }
- (void)keyDown:(NSEvent*)event {
    if (standalone && [event.characters isEqualToString:@" "]) {
        if (!event.isARepeat) [self togglePlayback];
        return;
    }
    [super keyDown:event];
}

- (void)rightMouseDown:(NSEvent*)event {
    auto pt = [self convertPoint:event.locationInWindow fromView:nil];
    if (gridHit(pt).row >= 0) [self mouseDown:event];
}
- (void)mouseDown:(NSEvent*)event {
    if (!instrument) return;
    [self setNeedsDisplay:YES];
    origin = [self convertPoint:event.locationInWindow fromView:nil];
    auto hit = [&](NSRect r) { return NSPointInRect(origin, r); };
    auto& seq = instrument->project.sequence;
    auto& pattern = seq.patterns[displayBank];
    const auto p = instrument->values();
    if (hit(playRect)) {
        [self togglePlayback];
        return;
    }
    for (int i = 0; i < 3; ++i) {
        if (hit(modeRect(i))) {
            if (i == PatternLoop) seq.selected = displayBank;
            if (i == Song) follow = true;
            seq.mode = i;
            if (i == Live) instrument->previewing = false;
            instrument->publish();
            return;
        }
    }
    if (hit(kitPage) || hit(percPage)) { percussion = hit(percPage); return; }
    if (hit(followRect) && seq.mode == Song) {
        follow = !follow;
        if (!follow) {
            seq.selected = displayBank;
            instrument->publish();
        }
        return;
    }
    if (hit(exportRect)) { [self exportSong]; return; }
    if (hit(loadRect)) { [self loadAudio]; return; }
    if (hit(sampleRect)) {
        if (event.modifierFlags & NSEventModifierFlagOption) {
            instrument->project.sample = factorySample();
            instrument->publish();
        }
        instrument->strike = tracks - 1;
        return;
    }
    if (hit(waveRect)) { [self singleEdit:Square value:origin.x > NSMidX(waveRect)]; return; }
    if (hit(reverseRect)) { [self singleEdit:Reverse value:p[Reverse] < .5]; return; }
    for (int i = 0; i < ParamCount; ++i) {
        if (i == Square || i == Reverse) continue;
        if (i == Tempo ? hit(bpmRect) : hit(knobRect(i))) {
            if (i == Tempo && instrument->hostTempo) {
                [self message:@"Stop the DAW to adjust the preview and WAV tempo."];
                return;
            }
            if (event.clickCount == 2) [self singleEdit:i value:controls[i].initial];
            else {
                knob = i;
                initial = p[i];
                instrument->beginEdit(i);
            }
            return;
        }
    }
    for (int i = 0; i < slots; ++i)
        if (hit(sceneRect(i))) { [self editScene:i]; return; }
    for (int i = 0; i < banks; ++i) {
        if (hit(bankRect(i))) {
            follow = false;
            displayBank = i;
            seq.selected = i;
            instrument->publish();
            return;
        }
    }
    for (int i = 0; i < 5; ++i) {
        if (!hit(actionRect(i))) continue;
        if (i == 1) {
            clipboard = pattern;
            [self message:[@"Copied pattern " stringByAppendingString:bankName(displayBank)]];
            return;
        }
        if (i == 4) {
            if (undo) {
                seq = undo->sequence;
                if (undo->controls) {
                    for (int id = 0; id < ParamCount; ++id)
                        instrument->edit(id, (*undo->controls)[id]);
                    if (seq.mode == Live || (seq.mode == Song && !seq.length()))
                        instrument->previewing = false;
                }
                undo.reset();
            }
        } else {
            if (i == 2 && !clipboard) return;
            undo = Undo{seq};
            if (i == 0) generateBass(pattern, arc4random());
            if (i == 2) pattern = *clipboard;
            if (i == 3) pattern = {};
        }
        instrument->publish();
        return;
    }
    for (int row = 0; row < 12; ++row) {
        if (row == 1 || row == 2) continue;
        int track = trackFor(row, percussion);
        if (hit(trackLabel(row))) {
            if (track > 0 && track <= drumCount) {
                drumLevel = track;
                initial = seq.levels[track - 1];
            }
            instrument->strike = track ? track : 33 * tracks;
            return;
        }
        if (hit(muteRect(row))) {
            undo = Undo{seq};
            seq.mute[track] ^= 1;
            instrument->publish();
            return;
        }
    }
    drag = gridHit(origin);
    if (drag.row < 0) return;
    undo = Undo{seq};
    editBank = displayBank;
    auto& value = field(pattern, drag, percussion);
    const bool accent = (event.modifierFlags & (NSEventModifierFlagShift | NSEventModifierFlagControl))
                        || event.type == NSEventTypeRightMouseDown;
    if (drag.row == 0) {
        startingPitch = value;
        pitchMoved = false;
        if (!value) value = 33;
        if (accent) {
            pattern.accents[drag.column] ^= 1;
            drag = {};
        }
        if (instrument->playingStep < 0) instrument->strike = value * tracks;
    } else {
        if (drag.row >= 3 && accent) value = value == 2 ? 1 : 2;
        else value = value ? 0 : 1;
        paint = value;
        if (drag.row >= 3 && value && instrument->playingStep < 0) instrument->strike = trackFor(drag.row, percussion);
        if (event.type == NSEventTypeRightMouseDown) drag = {};
    }
    instrument->publish();
}
- (void)mouseDragged:(NSEvent*)event {
    if (!instrument) return;
    auto pt = [self convertPoint:event.locationInWindow fromView:nil];
    double dy = origin.y - pt.y;
    if (drumLevel > 0) {
        auto& seq = instrument->project.sequence;
        auto& level = seq.levels[drumLevel - 1];
        int value = std::clamp(int(std::round(initial + dy)), 0, 100);
        if (level == value) return;
        if (level == initial) undo = Undo{seq};
        level = value;
        instrument->publish();
        [self message:[NSString stringWithFormat:@"%@   LEVEL  %d", str(trackNames[drumLevel]), value]];
        return;
    }
    if (knob >= 0) {
        double scale = event.modifierFlags & NSEventModifierFlagShift ? 900 : 150;
        double value = std::clamp(initial + dy / scale, 0., 1.);
        if (knob == Tempo) value = std::round(value * 100.) / 100.;
        if (undo) undo->controls.reset();
        instrument->edit(knob, value);
        return;
    }
    if (drag.row < 0) return;
    auto& pattern = instrument->project.sequence.patterns[editBank];
    if (drag.row == 0) {
        if (!pitchMoved && std::abs(dy) < 3) return;
        pitchMoved = true;
        int note = std::clamp(int(startingPitch ?: 33) + int(std::round(dy / 5)), 24, 72);
        auto& previous = field(pattern, drag, percussion);
        if (note == previous) return;
        previous = note;
        if (instrument->playingStep < 0) instrument->strike = note * tracks;
    } else {
        auto next = gridHit(pt);
        if (next.row != drag.row || next.column == drag.column) return;
        const int direction = next.column > drag.column ? 1 : -1;
        while (next.column != drag.column) {
            drag.column += direction;
            field(pattern, drag, percussion) = paint;
        }
    }
    instrument->publish();
}
- (void)mouseUp:(NSEvent*)event {
    if (!instrument) return;
    if (knob >= 0) instrument->endEdit(knob);
    knob = -1;
    drumLevel = 0;
    [self setNeedsDisplay:YES];
    if (drag.row == 0 && startingPitch && !pitchMoved) {
        auto& pattern = instrument->project.sequence.patterns[editBank];
        field(pattern, drag, percussion) = 0;
        instrument->publish();
    }
    drag = {};
}
@end
