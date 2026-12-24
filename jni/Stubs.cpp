#include <string>

#include "util/ProgramMemoryChecker.h"

namespace RBX
{
    PmcHashContainer pmcHash;
    PmcHashContainer::PmcHashContainer(const PmcHashContainer& init) : nonce(init.nonce), hash(init.hash) {}

    namespace Security
    {
        volatile const size_t rbxGoldHash = 0;
    }
}

bool b16VoiceToggle(int) { return false; }
bool b16ShowKeyboard() { return false; }
double b16VoiceGetLevel(int) { return 0.0; }
void b16VoiceSetGain(int, double) {}
void b16VoiceReceive(const unsigned char*, int) {}
int b16PcmOpen(int, int) { return -1; }
void b16PcmClose(int) {}
void b16PcmPush(int, const short*, int) {}
void b16PcmFlush(int) {}
void b16PcmSetState(int, bool, float) {}
