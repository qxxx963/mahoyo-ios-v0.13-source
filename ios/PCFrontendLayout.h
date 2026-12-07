#pragma once
#include "GameCanvas.h"
#include <string_view>
#include <string>
namespace woh_ios {
// Atlas dimensions and visible row/column boundaries checked against actual
// Steam data00000.hfa. Screen positions below remain port layout choices.
inline constexpr int saveSlotCount=12, savePageSize=3, savePageCount=4;
inline int saveSlotAt(int page,int cell){return page>=0&&page<savePageCount&&cell>=0&&cell<savePageSize?page*savePageSize+cell+1:0;}
inline CanvasRect saveCardRect(int cell){if(cell<0||cell>=savePageSize)return {0,0,0,0};return {180.,126.+cell*250.,1560.,240.};}
inline bool atlasSize(double w,double h,int expectedW,int expectedH){return w==expectedW&&h==expectedH;}
// Centered positions based on measured native atlas sizes; PC screen anchors remain unverified.
inline CanvasRect configFrameRect(){return {50,72,1820,936};}
inline CanvasRect configTabRect(int i){return i>=0&&i<5?CanvasRect{145.+326.*i,174,326,90}:CanvasRect{};}
inline CanvasRect configSliderRect(int i){return i>=0&&i<4?CanvasRect{280,300.+135.*i,1370,110}:CanvasRect{};}
inline CanvasRect saveThumbnailRect(CanvasRect card){return {card.x+64,card.y+70,288,162};}
inline CanvasRect configRailCrop(bool active){return {0.,active?0.:34.,896.,34.};}
inline CanvasRect configKnobCrop(bool active){return {0.,active?0.:68.,64.,64.};}
inline CanvasRect saveFrameCrop(bool highlighted){return {0.,highlighted?0.:240.,1560.,240.};}
inline CanvasRect saveTitleCrop(bool saving){return {0.,saving?0.:76.,1920.,76.};}
inline CanvasRect saveArrowCrop(bool next,bool highlighted){return {next?84.:0.,highlighted?84.:0.,84.,84.};}
inline CanvasRect saveNumberCrop(int page,bool current,bool pressed){if(page<0||page>=savePageCount)return {0,0,0,0};return {128.*page,pressed?192.:(current?96.:0.),80.,72.};}
inline CanvasRect historyVoiceCrop(bool active){return {active?100.:0.,0.,100.,128.};}
inline CanvasRect historyFrameCrop(bool active){return {0.,active?280.:0.,1796.,280.};}
inline CanvasRect configTabCrop(int index,bool selected,bool pressed){if(index<0||index>=5)return {0,0,0,0};return {6.+326.*index,pressed?180.:(selected?90.:0.),326.,90.};}
inline CanvasRect configToggleCrop(bool enabled,bool pressed){return {enabled?235.:0.,pressed?0.:91.,235.,91.};}
inline CanvasRect choiceButtonCrop(bool pressed){return {0.,pressed?0.:91.,604.,88.};}
inline CanvasRect configResetCrop(bool pressed){return {0.,pressed?29.:205.,608.,88.};}
inline CanvasRect extraMenuCrop(int row,bool pressed){if(row<0||row>=4)return {0,0,0,0};return {0.,pressed?552.+106.*row:106.*row,612.,106.};}
inline CanvasRect musicControlCrop(int column,bool pressed){if(column<0||column>=5)return {0,0,0,0};constexpr int starts[]={0,137,276,415,554};constexpr int ends[]={137,276,415,554,688};return {double(starts[column]),pressed?116.:0.,double(ends[column]-starts[column]),pressed?68.:60.};}
inline constexpr int galleryPageSize=20,galleryPageCount=21;
inline int galleryIdAt(int page,int cell){return page>=0&&page<galleryPageCount&&cell>=0&&cell<galleryPageSize?page*galleryPageSize+cell:-1;}
inline CanvasRect galleryCardRect(int cell){if(cell<0||cell>=galleryPageSize)return {0,0,0,0};return {60.+(cell%5)*360.,90.+(cell/5)*216.,360.,216.};}
inline CanvasRect galleryPageCrop(int page,bool current){if(page<0||page>=galleryPageCount)return {0,0,0,0};return {20.+77.*page,current?78.:156.,77.,78.};}
inline CanvasRect galleryArrowCrop(bool next,bool pressed){return {next?80.:0.,pressed?76.:0.,80.,76.};}
inline constexpr int musicPageSize=14,musicPageCount=4;
inline int musicRowAt(int page,int cell){return page>=0&&page<musicPageCount&&cell>=0&&cell<musicPageSize?page*musicPageSize+cell:-1;}
inline CanvasRect musicTrackRect(int cell){if(cell<0||cell>=musicPageSize)return {0,0,0,0};return {210.+(cell/7)*780.,120.+(cell%7)*110.,720.,96.};}
inline constexpr int archivePageSize=12;
inline CanvasRect archiveEntryRect(int cell){if(cell<0||cell>=archivePageSize)return {0,0,0,0};return {125.+(cell%3)*570.,145.+(cell/3)*185.,530.,165.};}
inline constexpr int textChoicePageSize=6;
inline CanvasRect textChoiceRect(int cell){if(cell<0||cell>=textChoicePageSize)return {0,0,0,0};return {330.,180.+cell*116.,1260.,100.};}
inline constexpr int teatimeAtlasWidth=440,teatimeAtlasHeight=457,teatimeCellHeight=112;
inline constexpr std::string_view teatimeKeys[]={"archive","save","title","next"};
inline std::string teatimeAsset(std::string_view key,bool white){for(auto k:teatimeKeys)if(k==key)return "teatime_"+std::string(key)+(white?"_w_ja.cbg":"_b_ja.cbg");return {};}
inline CanvasRect teatimeButtonCrop(int row){return row>=0&&row<4?CanvasRect{0.,double(row*teatimeCellHeight),double(teatimeAtlasWidth),double(teatimeCellHeight)}:CanvasRect{};}
// Port arrangement and provisional state mapping; native asset sizes are exact.
inline CanvasRect teatimeButtonRect(int i){return i>=0&&i<4?CanvasRect{740.,260.+145.*i,440.,112.}:CanvasRect{};}
inline int teatimeStateRow(bool white,bool pressed,bool enabled){return white?(pressed||!enabled?2:3):(!enabled?3:pressed?1:0);}
inline CanvasRect historyContentRect(){return {62.,100.,1796.,830.};}
inline bool originalRailShape(double w,double h){return std::isfinite(w)&&std::isfinite(h)&&w>=64&&w<=1920&&h>=2&&h<=128&&w/h>=5;}
inline bool originalKnobShape(double w,double h){return std::isfinite(w)&&std::isfinite(h)&&w>=8&&h>=8&&w<=128&&h<=128&&w/h>=.45&&w/h<=2.2;}
inline bool originalPanelShape(double w,double h){return std::isfinite(w)&&std::isfinite(h)&&w>=128&&h>=64&&w<=1920&&h<=1080&&w/h>=1.1&&w/h<=3.5;}
inline double sliderProgress(double value,double low,double high){return std::isfinite(value)&&std::isfinite(low)&&std::isfinite(high)&&high>low?std::clamp((value-low)/(high-low),0.,1.):0.;}
}
