#include "ImageTexturePolicy.h"
#include <cstdlib>
#include <iostream>
#include <utility>
#include <vector>

static void check(bool ok, const char *message) {
    if (!ok) {
        std::cerr << "Image texture policy regression: " << message << '\n';
        std::exit(1);
    }
}

int main() {
    using namespace woh_ios;
    check(imageTextureSample(1920, 1080) == 1, "ordinary scene image remains full resolution");
    check(imageTextureSample(6632, 5102) == 2, "32M-plus MZP image is sampled to a safe texture");
    check(imageTextureSample(5102, 8672) == 2, "tall image is sampled below the side limit");
    check(imageTextureSample(13772, 1532) == 2, "wide image is sampled below the side limit");
    check(imageTextureSample(13512, 187) == 2, "wide strip is sampled below the side limit");
    check(imageTextureSample(0, 100) == 0, "zero width is rejected");

    const std::vector<std::pair<uint32_t, uint32_t>> sources = {
        {6632, 5102}, {5102, 8672}, {13772, 1532}, {13512, 187},
        {65535, 65535}, {8192, 4096}, {8193, 4096}, {1920, 1080}
    };
    for (auto [width, height] : sources) {
        auto sample = imageTextureSample(width, height);
        check(sample > 0, "valid dimensions produce a sample factor");
        auto outW = imageTextureCeilDiv(width, sample);
        auto outH = imageTextureCeilDiv(height, sample);
        check(outW <= imageTextureMaxDimension && outH <= imageTextureMaxDimension,
              "sampled dimensions respect the Metal side limit");
        check(imageTextureDecodedBytes(width,height)==outW*outH*4,"preflight matches sampled RGBA size");
        check(outW * outH <= imageTextureMaxPixels,
              "sampled dimensions respect the pixel budget");
    }
    check(imageTextureDecodedBytes(0,100)==0,"invalid dimensions have no cost");
    check(imageTextureDecodedBytes(8193,4096)==4097ULL*2048*4,"odd sampled width rounds up");
    check(imageTextureFits(8192, 4096), "exact pixel-budget boundary fits");
    check(!imageTextureFits(8193, 4096), "side overflow is rejected");
    check(!imageTextureFits(6632, 5102), "the reported image exceeds the upload budget");
    check(imageTextureSourceStart(1, 2, .5) == 0, "sampled crop start rounds outward");
    check(imageTextureSourceEnd(2, 2, .5) == 1, "sampled crop end rounds outward");
    check(imageTextureSourceEnd(6632, 2, .5) == 3316, "even full-width crop reaches sampled edge");
    check(imageTextureSourceEnd(5, 2, .5) == 3, "odd-sized source keeps final partial sample");
    check(imageTextureSourceStart(5, 1, .5) == 2.5, "fractionally resized PNG uses its scale ratio");
    std::cout << "Image texture bounds and oversized-image sampling tests passed\n";
}
