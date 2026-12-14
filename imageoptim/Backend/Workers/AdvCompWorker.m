//
//  AdvCompWorker.m
//
//  Created by porneL on 30.wrz.07.
//

#import "AdvCompWorker.h"
#import "../Job.h"
#import "../TempFile.h"
#import "../../log.h"

@implementation AdvCompWorker

- (instancetype)initWithLevel:(NSInteger)aLevel file:(Job *)aFile {
    (void)aLevel;
    return [super initWithFile:aFile];
}

- (NSInteger)settingsIdentifier {
    return 0;
}

- (BOOL)optimizeFile:(File *)file toTempPath:(NSURL *)temp {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSError *error = nil;

    if (![fm copyItemAtURL:file.path toURL:temp error:&error]) {
        IOWarn("Can't make temp copy of %@ in %@; %@", file.path, temp.path, error);
        return NO;
    }

    NSMutableArray* args = [NSMutableArray arrayWithObjects:@"-3", @"-z", @"--", temp.path, nil];

    if (![self taskForKey:@"AdvPng" bundleName:@"advpng" arguments:args]) {
        return NO;
    }

    NSPipe *commandPipe = [NSPipe pipe];
    NSFileHandle *commandHandle = [commandPipe fileHandleForReading];

    [task setStandardOutput:commandPipe];
    [task setStandardError:commandPipe];

    [self launchTask];

    [self parseLinesFromHandle:commandHandle];
    BOOL ok = [self waitUntilTaskExit];

    [commandHandle closeFile];

    if (!ok) return NO;

    return [job setFileOptimized:[file tempCopyOfPath:temp size:fileSizeOptimized] toolName:@"AdvPNG"];
}

- (BOOL)parseLine:(NSString *)line {
    NSScanner *scan = [NSScanner scannerWithString:line];

    int original, optimized;

    if ([scan scanInt:&original] && [scan scanInt:&optimized]) {
        fileSizeOptimized = optimized;
        return YES;
    }
    return NO;
}

@end
