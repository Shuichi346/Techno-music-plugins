#import "MusicTools.h"

#include "Instrument.h"

namespace acid::mcp {
namespace {

// Tempo has its own field in BPM. Other keys follow the parameter ID order.
NSString* const controlKeys[] = {
    @"cutoff", @"resonance", @"env_mod", @"decay", @"accent", @"drive", @"bass_level",
    @"kick_tune", @"kick_decay", @"snare_snap", @"hat_decay", @"drum_level",
    @"sample_start", @"sample_pitch", @"sample_decay", @"sample_level",
    @"swing", @"motion", @"echo", @"feedback", @"volume", @"square", @"reverse"
};
static_assert(std::size(controlKeys) == Tempo && Tempo + 1 == ParamCount);

NSString* voice(int track) {
    return [@(trackNames[track]).lowercaseString stringByReplacingOccurrencesOfString:@" " withString:@"_"];
}

NSArray* modes() {
    return @[@"loop", @"song", @"midi"];
}

NSString* bankName(int bank) {
    return [NSString stringWithFormat:@"%c", 'A' + bank];
}

int bankIndex(NSString* name) {
    return [name characterAtIndex:0] - 'A';
}

NSDictionary* object(NSDictionary* fields, NSString* description, NSArray* required = @[]) {
    return @{@"type": @"object", @"properties": fields, @"required": required,
             @"additionalProperties": @NO, @"description": description};
}

NSDictionary* integer(int low, int high) {
    return @{@"type": @"integer", @"minimum": @(low), @"maximum": @(high)};
}

NSDictionary* makeSchema() {
    NSDictionary* boolean = @{@"type": @"boolean"};
    NSDictionary* bank = @{@"type": @"string", @"pattern": @"^[A-H]$"};
    NSDictionary* flagRow = @{@"type": @"string", @"pattern": @"^[.x]{16}$"};
    NSDictionary* hitRow = @{@"type": @"string", @"pattern": @"^[.xX]{16}$"};
    NSMutableDictionary* hitRows = [NSMutableDictionary dictionary];
    NSMutableDictionary* mutes = [NSMutableDictionary dictionary];
    NSMutableDictionary* levels = [NSMutableDictionary dictionary];
    for (int t = 0; t < tracks; ++t) {
        NSString* key = voice(t);
        mutes[key] = boolean;
        if (t > 0) hitRows[key] = hitRow;
        if (t > 0 && t <= drumCount) levels[key] = integer(0, 100);
    }
    NSMutableDictionary* knobs = [NSMutableDictionary dictionary];
    for (NSString* key : controlKeys)
        knobs[key] = @{@"type": @"number", @"minimum": @0, @"maximum": @1};

    NSDictionary* pattern = object(@{
        @"bank": bank, @"clear": boolean, @"copy_from": bank,
        @"bass": @{@"type": @"array", @"minItems": @(steps), @"maxItems": @(steps),
                   @"items": @{@"type": @"integer", @"anyOf": @[@{@"const": @0}, integer(24, 72)]},
                   @"description": @"16 MIDI pitches (24–72, A1 = 33), 0 for a rest."},
        @"accents": flagRow, @"slides": flagRow,
        @"hits": object(hitRows, @"16 steps per drum or sample row. '.' rest, 'x' hit, 'X' accent. "
                                  "Sample hits retrigger the project's shared audio clip.")
    }, @"One bar of 4/4. Optional clear:true or copy_from replaces the bank before editing rows. "
        "For bass accents and slides, use 16 characters, '.' off and 'x' on. Slide from a note into the next step.",
        @[@"bank"]);
    NSDictionary* scene = object(@{@"bank": bank, @"bars": integer(0, 16)},
                                 @"Repeat this bank for the specified bars. 0 skips the slot.", @[@"bank", @"bars"]);

    NSMutableDictionary* edit = [object(@{
        @"reset": @{@"type": @"boolean", @"description": @"Only for a fresh composition. Stops playback, clears "
                    "all banks and song slots, restores controls, mutes and levels, selects A in song mode, "
                    "and keeps the loaded sample. Applied before all other fields."},
        @"bpm": integer(90, 190),
        @"mode": @{@"type": @"string", @"enum": modes()},
        @"selected": bank,
        @"controls": object(knobs, @"Global controls, 0–1. Use 0/1 for square and reverse. "
                                    "Sample pitch 0.5 is unison (0–1 covers ±24 semitones)."),
        @"mutes": object(mutes, @"True silences that voice across all banks."),
        @"levels": object(levels, @"Individual drum levels, 0–100 (default 80). Use controls for bass and sample."),
        @"patterns": @{@"type": @"array", @"minItems": @1, @"maxItems": @(banks), @"items": pattern,
                       @"description": @"Edit banks A–H in order, once each. Copying sees earlier edits in this list."},
        @"arrangement": @{@"type": @"array", @"maxItems": @(slots), @"items": scene,
                          @"description": @"Replace the entire song order. WAV export plays this even in loop mode. "
                                          "An empty array clears it."}
    }, @"Omitted fields, banks and rows are preserved unless explicitly reset or cleared.") mutableCopy];
    edit[@"minProperties"] = @1;
    return edit;
}

// Check the shapes, keys, types and bounds declared above before indexing
// any fixed-size engine arrays. Musical constraints are checked separately.
NSString* validate(id value, NSDictionary* schema, NSString* path) {
    NSString* type = schema[@"type"];
    if ([type isEqual:@"object"] && [value isKindOfClass:NSDictionary.class]) {
        NSDictionary* fields = schema[@"properties"];
        for (NSString* key in schema[@"required"])
            if (!value[key]) return [NSString stringWithFormat:@"%@ requires %@.", path, key];
        for (NSString* key in value) {
            if (!fields[key]) return [NSString stringWithFormat:@"Unknown field %@.%@.", path, key];
            NSString* child = [NSString stringWithFormat:@"%@.%@", path, key];
            if (NSString* error = validate(value[key], fields[key], child)) return error;
        }
        return nil;
    }
    if ([type isEqual:@"array"] && [value isKindOfClass:NSArray.class]) {
        NSArray* list = value;
        NSUInteger low = [schema[@"minItems"] unsignedIntegerValue];
        NSUInteger high = [schema[@"maxItems"] unsignedIntegerValue];
        if (list.count < low || list.count > high) {
            NSString* range = low == high ? [@(low) stringValue] : [NSString stringWithFormat:@"%lu–%lu", low, high];
            return [NSString stringWithFormat:@"%@ needs %@ entries.", path, range];
        }
        for (NSUInteger i = 0; i < list.count; ++i) {
            NSString* child = [NSString stringWithFormat:@"%@[%lu]", path, i];
            if (NSString* error = validate(list[i], schema[@"items"], child)) return error;
        }
        return nil;
    }
    if ([type isEqual:@"string"] && [value isKindOfClass:NSString.class]) {
        NSString* pattern = schema[@"pattern"];
        if (pattern) {
            NSString* text = value;
            NSRange match = [text rangeOfString:pattern options:NSRegularExpressionSearch];
            if (match.location != 0 || match.length != text.length)
                return [NSString stringWithFormat:@"%@ must match %@.", path, pattern];
        }
        NSArray* choices = schema[@"enum"];
        if (choices && ![choices containsObject:value])
            return [NSString stringWithFormat:@"%@ must be one of %@.", path, [choices componentsJoinedByString:@", "]];
        return nil;
    }
    if ([value isKindOfClass:NSNumber.class]) {
        bool boolean = CFGetTypeID((__bridge CFTypeRef)value) == CFBooleanGetTypeID();
        if (boolean && [type isEqual:@"boolean"]) return nil;
        bool whole = [type isEqual:@"integer"];
        if (!boolean && (whole || [type isEqual:@"number"])) {
            double number = [value doubleValue];
            if (!std::isfinite(number) || (whole && number != std::floor(number)))
                return [NSString stringWithFormat:@"%@ must be a finite %@.", path, type];
            if (schema[@"minimum"] && (number < [schema[@"minimum"] doubleValue] || number > [schema[@"maximum"] doubleValue]))
                return [NSString stringWithFormat:@"%@ must be in %@–%@.", path, schema[@"minimum"], schema[@"maximum"]];
            return nil;
        }
    }
    return [NSString stringWithFormat:@"%@ must have type %@.", path, type];
}

NSString* updatePattern(Pattern& pattern, NSDictionary* edit) {
    NSArray* bass = edit[@"bass"];
    if (bass) {
        for (int i = 0; i < steps; ++i) {
            double note = [bass[i] doubleValue];
            if (note != 0 && (note < 24 || note > 72))
                return [NSString stringWithFormat:@"Bank %@ bass step %d needs MIDI 24–72 or 0.", edit[@"bank"], i + 1];
            pattern.notes[i] = static_cast<uint8_t>(note);
        }
    }
    auto readRow = [](NSString* row, auto& output) {
        if (!row) return;
        for (int i = 0; i < steps; ++i) {
            unichar hit = [row characterAtIndex:i];
            output[i] = hit == 'X' ? 2 : hit == 'x' ? 1 : 0;
        }
    };
    readRow(edit[@"accents"], pattern.accents);
    readRow(edit[@"slides"], pattern.slides);
    for (int t = 1; t < tracks; ++t)
        readRow(edit[@"hits"][voice(t)], pattern.hits[t - 1]);
    return nil;
}

NSString* rowText(const std::array<uint8_t, steps>& row) {
    char text[steps + 1] {};
    for (int i = 0; i < steps; ++i)
        text[i] = ".xX"[row[i]];
    return @(text);
}

NSDictionary* describePattern(int bank, const Pattern& pattern) {
    NSMutableArray* bass = [NSMutableArray array];
    for (auto note : pattern.notes) [bass addObject:@(note)];
    NSMutableDictionary* hits = [NSMutableDictionary dictionary];
    for (int t = 1; t < tracks; ++t) {
        const auto& row = pattern.hits[t - 1];
        if (std::any_of(row.begin(), row.end(), [](uint8_t hit) { return hit != 0; }))
            hits[voice(t)] = rowText(row);
    }
    return @{@"bank": bankName(bank), @"bass": bass, @"accents": rowText(pattern.accents),
             @"slides": rowText(pattern.slides), @"hits": hits};
}

} // namespace

NSDictionary* editSchema() {
    static NSDictionary* const schema = makeSchema();
    return schema;
}

NSString* validateArguments(NSDictionary* arguments, NSDictionary* schema) {
    return validate(arguments, schema, @"arguments");
}

NSDictionary* describeMusic(const Instrument& instrument) {
    const auto& seq = instrument.project.sequence;
    const auto values = instrument.values();
    NSMutableDictionary* knobs = [NSMutableDictionary dictionary];
    NSMutableDictionary* mutes = [NSMutableDictionary dictionary];
    NSMutableDictionary* levels = [NSMutableDictionary dictionary];
    for (int i = 0; i < Tempo; ++i) knobs[controlKeys[i]] = @(values[i]);
    for (int t = 0; t < tracks; ++t) {
        mutes[voice(t)] = @(seq.mute[t] != 0);
        if (t > 0 && t <= drumCount) levels[voice(t)] = @(seq.levels[t - 1]);
    }
    NSMutableArray* patterns = [NSMutableArray array];
    for (int i = 0; i < banks; ++i) [patterns addObject:describePattern(i, seq.patterns[i])];
    NSMutableArray* arrangement = [NSMutableArray array];
    int count = slots;
    while (count && seq.scenes[count - 1] == Scene{}) --count;
    for (int i = 0; i < count; ++i) {
        auto scene = seq.scenes[i];
        [arrangement addObject:@{@"bank": bankName(scene.bank), @"bars": @(scene.bars)}];
    }
    return @{@"bpm": @(previewBpm(values)), @"mode": modes()[seq.mode], @"selected": bankName(seq.selected),
             @"controls": knobs, @"mutes": mutes, @"levels": levels, @"patterns": patterns,
             @"arrangement": arrangement, @"bars": @(seq.length()),
             @"sample": @(instrument.project.sample->name.c_str()) ?: @"Unnamed"};
}

NSString* applyEdit(Instrument& instrument, NSDictionary* edit) {
    if (NSString* error = validate(edit, editSchema(), @"edit")) return error;
    if (!edit.count) return @"Provide at least one musical edit.";

    const bool reset = [edit[@"reset"] boolValue];
    const auto before = instrument.values();
    auto values = reset ? defaults() : before;
    auto seq = reset ? Sequence{} : instrument.project.sequence;
    if (reset) seq.selected = 0;
    if (edit[@"mode"]) seq.mode = [modes() indexOfObject:edit[@"mode"]];
    if (edit[@"selected"]) seq.selected = bankIndex(edit[@"selected"]);
    if (edit[@"bpm"]) values[Tempo] = ([edit[@"bpm"] intValue] - 90) / 100.f;
    for (int i = 0; i < Tempo; ++i)
        if (NSNumber* knob = edit[@"controls"][controlKeys[i]]) values[i] = knob.floatValue;
    for (int t = 0; t < tracks; ++t) {
        NSString* key = voice(t);
        if (NSNumber* mute = edit[@"mutes"][key]) seq.mute[t] = mute.boolValue;
        if (t > 0 && t <= drumCount && edit[@"levels"][key])
            seq.levels[t - 1] = [edit[@"levels"][key] intValue];
    }
    std::array<bool, banks> seen {};
    for (NSDictionary* change in edit[@"patterns"]) {
        int bank = bankIndex(change[@"bank"]);
        if (seen[bank]) return @"Edit each destination bank only once per call.";
        seen[bank] = true;
        auto& pattern = seq.patterns[bank];
        if ([change[@"clear"] boolValue]) {
            if (change[@"copy_from"]) return @"Use clear or copy_from, not both.";
            pattern = {};
        }
        if (NSString* source = change[@"copy_from"]) pattern = seq.patterns[bankIndex(source)];
        if (NSString* error = updatePattern(pattern, change)) return error;
    }
    if (NSArray* order = edit[@"arrangement"]) {
        seq.scenes = {};
        int index = 0;
        for (NSDictionary* scene in order) {
            auto& entry = seq.scenes[index++];
            entry.bank = bankIndex(scene[@"bank"]);
            entry.bars = [scene[@"bars"] intValue];
        }
    }
    if (!seq.valid()) return @"Invalid sequence.";

    // Nothing above mutates the live instrument. Only a reset invalidates
    // the playhead; ordinary edits can be auditioned while looping.
    if (reset || seq.mode == Live || (seq.mode == Song && !seq.length()))
        instrument.previewing = false;
    for (int i = 0; i < ParamCount; ++i)
        if (values[i] != before[i]) instrument.edit(i, values[i]);
    if (reset || seq != instrument.project.sequence) {
        if (reset) ++instrument.project.revision;
        instrument.project.sequence = seq;
        instrument.publish();
    }
    return nil;
}

} // namespace acid::mcp
