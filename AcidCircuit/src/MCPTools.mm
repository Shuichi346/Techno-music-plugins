#import "MCPTools.h"
#import "Document.h"
#import "MCPLink.h"
#import "MCPServer.h"
#import "MusicTools.h"

#include "Export.h"

#include <cstdio>
#include <fcntl.h>
#include <sys/stat.h>
#include <unistd.h>

namespace acid::mcp {
namespace {

NSDictionary* tool(NSString* name, NSString* description, NSDictionary* fields, NSArray* required,
                   bool readOnly = false, bool destructive = false) {
    return @{@"name": name, @"description": description,
             @"annotations": @{@"readOnlyHint": @(readOnly), @"destructiveHint": @(destructive),
                               @"openWorldHint": @NO},
             @"inputSchema": @{@"type": @"object", @"properties": fields, @"required": required,
                               @"additionalProperties": @NO}};
}

NSArray* musicTools() {
    auto text = [](NSString* description) {
        return @{@"type": @"string", @"description": description};
    };
    NSDictionary* file = text(@"A .acidcircuit filename in the music directory. No paths.");
    NSDictionary* live = text(@"A live ID shared via File > Copy MCP ID in Acid Circuit.");
    NSDictionary* project = text(@"A .acidcircuit filename or a user-supplied live ID.");
    return @[
        tool(@"list_music", @"List local projects and WAV/AIFF samples available to Acid Circuit.", @{}, @[], true),
        tool(@"inspect_project", @"Read tempo, controls, A-H patterns, mutes, mix, sample name and arrangement. "
             "Silent hit lanes are omitted. For a live ID also returns revision and playback status.",
             @{@"project": project}, @[@"project"], true),
        tool(@"compose_project", @"Create an editable techno project, or edit a shared window. Files start blank "
             "with the Orbit Am sample unless source is set. Include arrangement for WAV export. "
             "To edit a window in place, pass its live ID as name and latest revision. Omit source and sample. "
             "All edits are validated together. Live edits remain unsaved until the user saves or you save_copy.",
             @{@"name": text(@"New filename ending in .acidcircuit (never overwritten), or a live ID."),
               @"source": file, @"sample": text(@"Optional .wav, .aif or .aiff filename to embed from list_music."),
               @"revision": text(@"Required only for live edits. Copy revision from inspect_project."),
               @"edit": editSchema()}, @[@"name", @"edit"], false, true),
        tool(@"export_wav", @"Render the entire arrangement at the editor tempo, even in loop mode. "
             "Includes three seconds of decay. Returns stereo 48 kHz 24-bit WAV path and duration.",
             @{@"project": project, @"name": text(@"New filename ending in .wav. No paths.")},
             @[@"project", @"name"]),
        tool(@"open_project", @"Open an existing project in the standalone macOS editor for the user. "
             "Does not start playback or grant live access.", @{@"project": file}, @[@"project"]),
        tool(@"save_copy", @"Save a shared window as a new .acidcircuit file with its embedded sample. "
             "Leaves the window and original file unchanged.", @{@"editor": live, @"name": file}, @[@"editor", @"name"]),
        tool(@"set_playback", @"Play or stop a shared editor. Only start sound when requested. "
             "Use song or loop mode in the front Acid Circuit window.",
             @{@"editor": live, @"playing": @{@"type": @"boolean"}}, @[@"editor", @"playing"])
    ];
}

NSDictionary* fail(NSString** error, NSString* reason) {
    *error = reason;
    return nil;
}

bool validName(NSString* name, NSArray* extensions) {
    if (!name.length || [name hasPrefix:@"."] || [name containsString:@"/"] || [name containsString:@":"]
        || [name containsString:@"\\"] || [name rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].length)
        return false;
    return [extensions containsObject:name.pathExtension.lowercaseString];
}

NSArray* samples() {
    return @[@"wav", @"aif", @"aiff"];
}

bool regularFile(NSString* path) {
    struct stat info {};
    return lstat(path.fileSystemRepresentation, &info) == 0 && S_ISREG(info.st_mode);
}

NSDictionary* listMusic(NSString* directory, NSString** error) {
    NSError* issue = nil;
    NSArray* files = [NSFileManager.defaultManager contentsOfDirectoryAtPath:directory error:&issue];
    if (!files && !([issue.domain isEqual:NSCocoaErrorDomain] && issue.code == NSFileReadNoSuchFileError))
        return fail(error, issue.localizedDescription);
    NSMutableArray* result = [NSMutableArray array];
    NSArray* allowed = [samples() arrayByAddingObject:@"acidcircuit"];
    for (NSString* name in files)
        if (validName(name, allowed) && regularFile([directory stringByAppendingPathComponent:name]))
            [result addObject:name];
    [result sortUsingSelector:@selector(compare:)];
    return @{@"directory": directory, @"files": result};
}

NSData* readFile(NSString* path) {
    // Limit reads to a v1 project with the largest supported embedded sample.
    constexpr off_t maxSize = maxSampleFrames * 2 * sizeof(float) + 8192;
    int fd = open(path.fileSystemRepresentation, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC);
    if (fd < 0) return nil;
    struct stat info {};
    NSData* data = nil;
    if (fstat(fd, &info) == 0 && S_ISREG(info.st_mode) && info.st_size > 0 && info.st_size <= maxSize) {
        NSFileHandle* file = [[NSFileHandle alloc] initWithFileDescriptor:fd closeOnDealloc:NO];
        data = [file readDataUpToLength:info.st_size error:nil];
    }
    close(fd);
    return data;
}

bool load(Instrument& instrument, NSString* directory, NSString* project, NSString** error) {
    NSData* data = nil;
    if (isEditorID(project)) {
        NSDictionary* response = sendToEditor(project, @{@"action": @"snapshot"}, error);
        if (!response) return false;
        data = response[@"data"];
    } else if (validName(project, @[@"acidcircuit"])) {
        data = readFile([directory stringByAppendingPathComponent:project]);
    }
    if (![data isKindOfClass:NSData.class] || !readProject(instrument, data)) {
        *error = @"Choose a valid .acidcircuit file from list_music or a shared editor ID.";
        return false;
    }
    return true;
}

NSDictionary* save(NSString* path, NSData* data, NSDictionary* details, NSString** error) {
    NSError* issue = nil;
    if (![NSFileManager.defaultManager createDirectoryAtPath:path.stringByDeletingLastPathComponent
            withIntermediateDirectories:YES attributes:nil error:&issue])
        return fail(error, issue.localizedDescription);
    if (![data writeToFile:path options:NSDataWritingWithoutOverwriting error:&issue])
        return fail(error, issue.localizedDescription ?: @"Choose a new file name in a writable directory.");
    NSMutableDictionary* result = [details mutableCopy];
    result[@"path"] = path;
    result[@"bytes"] = @(data.length);
    return result;
}

NSDictionary* compose(NSString* directory, NSDictionary* args, NSString** error) {
    NSString* name = args[@"name"];
    if (isEditorID(name)) {
        if (!args[@"revision"] || args[@"source"] || args[@"sample"])
            return fail(error, @"Live edits require name, revision from inspect_project, and edit only.");
        return sendToEditor(name, @{@"action": @"edit", @"revision": args[@"revision"],
                                    @"edit": args[@"edit"]}, error);
    }
    if (!validName(name, @[@"acidcircuit"]) || args[@"revision"])
        return fail(error, @"Use a new .acidcircuit filename without a path or revision.");
    NSString* path = [directory stringByAppendingPathComponent:name];
    Instrument instrument(AudioOutput::sampleRate);
    if (NSString* source = args[@"source"]) {
        if (!validName(source, @[@"acidcircuit"]))
            return fail(error, @"Use a .acidcircuit file from list_music as source.");
        if (!load(instrument, directory, source, error)) return nil;
    } else {
        instrument.project.sequence = {};
        instrument.project.sequence.selected = 0;
    }
    if (NSString* sample = args[@"sample"]) {
        if (!validName(sample, samples()))
            return fail(error, @"Choose a WAV or AIFF filename from list_music.");
        NSString* audio = [directory stringByAppendingPathComponent:sample];
        if (!regularFile(audio)) return fail(error, @"Sample missing or not a regular file.");
        std::string reason;
        auto clip = loadSample(audio.fileSystemRepresentation, reason);
        if (!clip) return fail(error, @(reason.c_str()));
        instrument.project.sample = std::move(clip);
    }
    if (NSString* problem = applyEdit(instrument, args[@"edit"])) return fail(error, problem);
    return save(path, projectData(instrument), @{@"project": name, @"bpm": @(previewBpm(instrument.values())),
                @"bars": @(instrument.project.sequence.length())}, error);
}

NSDictionary* openProject(NSString* path, NSString** error) {
    dispatch_semaphore_t completed = dispatch_semaphore_create(0);
    __block NSError* issue = nil;
    [NSWorkspace.sharedWorkspace openURLs:@[[NSURL fileURLWithPath:path]]
        withApplicationAtURL:NSBundle.mainBundle.bundleURL configuration:NSWorkspaceOpenConfiguration.configuration
        completionHandler:^(NSRunningApplication*, NSError* failure) {
            issue = failure;
            dispatch_semaphore_signal(completed);
        }];
    if (dispatch_semaphore_wait(completed, dispatch_time(DISPATCH_TIME_NOW, 10 * NSEC_PER_SEC)))
        return fail(error, @"Launch not confirmed. Check the Acid Circuit window.");
    if (issue) return fail(error, issue.localizedDescription);
    return @{@"path": path};
}

NSDictionary* callTool(NSString* directory, NSString* tool, NSDictionary* args, NSString** error) {
    if ([tool isEqual:@"list_music"]) return listMusic(directory, error);
    if ([tool isEqual:@"compose_project"]) return compose(directory, args, error);
    if ([tool isEqual:@"set_playback"])
        return sendToEditor(args[@"editor"], @{@"action": @"playback", @"playing": args[@"playing"]}, error);

    NSString* project = args[@"project"] ?: args[@"editor"];
    NSString* name = args[@"name"];
    if ([tool isEqual:@"inspect_project"] && isEditorID(project))
        return sendToEditor(project, @{@"action": @"inspect"}, error);
    if ([tool isEqual:@"open_project"] && !validName(project, @[@"acidcircuit"]))
        return fail(error, @"Choose a .acidcircuit filename from list_music.");
    if ([tool isEqual:@"save_copy"] && (!isEditorID(project) || !validName(name, @[@"acidcircuit"])))
        return fail(error, @"Supply a live editor ID and a new .acidcircuit filename.");

    Instrument instrument(AudioOutput::sampleRate);
    if (!load(instrument, directory, project, error)) return nil;
    if ([tool isEqual:@"inspect_project"]) {
        NSMutableDictionary* state = [describeMusic(instrument) mutableCopy];
        state[@"project"] = project;
        return state;
    }
    if ([tool isEqual:@"open_project"])
        return openProject([directory stringByAppendingPathComponent:project], error);
    if ([tool isEqual:@"save_copy"])
        return save([directory stringByAppendingPathComponent:name], projectData(instrument), @{@"project": name}, error);

    if (![tool isEqual:@"export_wav"] || !validName(name, @[@"wav"]))
        return fail(error, @"Specify a new .wav filename without a path.");
    NSString* path = [directory stringByAppendingPathComponent:name];
    if ([NSFileManager.defaultManager fileExistsAtPath:path])
        return fail(error, @"WAV already exists. Choose a new name.");
    const auto& song = instrument.project;
    auto wav = renderSong(song.sequence, *song.sample, instrument.values());
    if (wav.empty()) return fail(error, @"Include at least one bar in the arrangement before WAV export.");
    NSData* data = [NSData dataWithBytesNoCopy:wav.data() length:wav.size() freeWhenDone:NO];
    return save(path, data, @{@"bars": @(song.sequence.length()), @"seconds": @((wav.size() - 44) / (6. * 48000))}, error);
}

} // namespace

int runServer(int argc, char* argv[]) {
    if (argc > 3) {
        std::fprintf(stderr, "Usage: AcidCircuit --mcp [music-directory]\n");
        return 2;
    }
    NSString* root = argc == 3 ? [NSString stringWithUTF8String:argv[2]]
                              : [NSHomeDirectory() stringByAppendingPathComponent:@"Music/Acid Circuit"];
    if (!root.length) return 2;
    NSString* directory = [NSURL fileURLWithPath:root isDirectory:YES].URLByStandardizingPath.path;
    return serve(musicTools(), ^NSDictionary*(NSDictionary* tool, NSDictionary* arguments, NSString** error) {
        if (NSString* problem = validateArguments(arguments, tool[@"inputSchema"])) return fail(error, problem);
        return callTool(directory, tool[@"name"], arguments, error);
    });
}

} // namespace acid::mcp
