#pragma once
#include <array>
#include <string_view>
namespace woh_ios {
inline constexpr int defaultLanguageIndex=0;
inline constexpr std::array<std::string_view,4> frontendLanguages{"zh-Hans","zh-Hant","ja","en"};
inline constexpr std::array<std::string_view,4> frontendSuffixes{"zc","zt","ja","en"};
inline constexpr bool validLanguageIndex(long long i){return i>=0&&i<4;}
inline constexpr int normalizedLanguageIndex(long long i){return validLanguageIndex(i)?int(i):defaultLanguageIndex;}
inline constexpr int frontendLanguageIndex(std::string_view code){for(int i=0;i<4;++i)if(frontendLanguages[i]==code)return i;return -1;}
}
