#pragma once
#import <UIKit/UIKit.h>
#include "SystemSound.h"
// Sent only for accepted UI input, never from drawing or state polling.
static inline void WOHPostSystemSound(UIView *source,woh_ios::SystemSound sound){
 if(source.window)[NSNotificationCenter.defaultCenter postNotificationName:@"woh.systemSound.input" object:source userInfo:@{@"id":@((int)sound)}];
}
