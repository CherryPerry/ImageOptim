//
//  AdvCompWorker.m
//
//  Created by porneL on 30.wrz.07.
//

#import "OxiPngWorker.h"
#import "../Job.h"
#import "../TempFile.h"

@implementation OxiPngWorker

- (instancetype)initWithLevel:(NSInteger)level stripMetadata:(BOOL)aStrip file:(Job *)aJob {
    if (self = [super initWithFile:aJob]) {
        optlevel = MAX(2, MIN(level, 6));
        strip = aStrip;
    }
    return self;
}


-(NSInteger)settingsIdentifier {
    // Level 6 swaps the main trial to Zopfli. Keep that bit in the cache key.
    BOOL useZopfli = optlevel >= 6;
    return 2 * (optlevel * 2 + strip) + (useZopfli ? 1 : 0);
}

-(BOOL)optimizeFile:(File *)file toTempPath:(NSURL *)temp {

    NSMutableArray *args = [NSMutableArray arrayWithObjects: [NSString stringWithFormat:@"-o%d",(int)(optlevel ? optlevel : 6)],
                            @"-i0", @"-a",
                            @"--out",temp.path,@"--",file.path,nil];
    // OxiPNG recommends --zopfli together with --fast. --fast restores the cheap
    // filter search that level 6 otherwise turns off; --zopfli replaces --zc 12.
    if (optlevel >= 6) {
        [args insertObject:@"--fast" atIndex:0];
        [args insertObject:@"--zopfli" atIndex:0];
    }
    if (strip) {
        [args insertObject:@"--strip=safe" atIndex:0];
    }

    if (![self taskForKey:@"OptiPng" bundleName:@"oxipng" arguments:args]) {
        return NO;
    }

    NSFileHandle *devnull = [NSFileHandle fileHandleWithNullDevice];

    [task setStandardInput:devnull];
    [task setStandardError:devnull];
    [task setStandardOutput:devnull];

    [self launchTask];

    BOOL ok = [self waitUntilTaskExit];

    if (!ok) return NO;

    return [job setFileOptimized:[file tempCopyOfPath:temp] toolName:@"OxiPNG"];
}

@end
