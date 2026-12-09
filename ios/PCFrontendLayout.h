// SPDX-License-Identifier: MPL-2.0
// Original project layout helpers plus adapted knife crop and layout rules; see THIRD_PARTY_NOTICES.md.
#pragma once
#include "GameCanvas.h"
#include "MusicNative.h"
#include "KnifeFrontendGeometry.h"
#include "../runtime/save_slots.h"
#include "../runtime/title_frontend.h"
#include <string_view>
#include <string>
namespace woh_ios {
// Atlas dimensions and visible row/column boundaries checked against actual
// Steam data00000.hfa. Save grid and pagination anchors from PC EXE;
// detail position, crop alignment and touch controls remain port choices.
inline constexpr int saveSlotCount=mahoyo::save::ordinarySlotCount, savePageSize=20, savePageCount=6;
static_assert(savePageSize*savePageCount==saveSlotCount);
inline int saveWrapPage(int page){return (page%savePageCount+savePageCount)%savePageCount;}
inline int saveSlotAt(int page,int cell){return page>=0&&page<savePageCount&&cell>=0&&cell<savePageSize?page*savePageSize+cell+1:0;}
inline CanvasRect saveCardRect(int cell){if(cell<0||cell>=savePageSize)return {0,0,0,0};return {210.+305.*(cell%5),50.+180.*(cell/5),272.,180.};}
inline bool atlasSize(double w,double h,int expectedW,int expectedH){return w==expectedW&&h==expectedH;}
// Centered positions based on measured native atlas sizes; PC screen anchors remain unverified.
// Stage4: PC CONF_PARTS resource table, crop cells verified against HFA and knife objtab.
// Screen positions remain Switch-derived (1920x1080 conversion), not proven PC anchors.
inline CanvasRect configVoiceFaceCrop(int i){return i>=0&&i<15?CanvasRect{24.+264*(i%3),24.+128*(i/3),238,116}:CanvasRect{};}
inline CanvasRect configVoiceFaceRect(int i){return i>=0&&i<15?CanvasRect{116.+572*(i%3),184.+128*(i/3),238,116}:CanvasRect{};}
inline CanvasRect configVoiceRailRect(int i){auto r=configVoiceFaceRect(i);return i>=0&&i<15?CanvasRect{r.x+251,r.y+68,307,32}:CanvasRect{};}
inline CanvasRect configVoiceRailCrop(bool active){return {0.,active?0.:32.,307.,32.};}
inline CanvasRect configVoiceHitRect(int i){auto r=configVoiceRailRect(i);return i>=0&&i<15?CanvasRect{r.x,r.y-32,r.w+12,96}:CanvasRect{};}
inline CanvasRect configVoiceKnobRect(int i,double t){auto r=configVoiceRailRect(i);return i>=0&&i<15?CanvasRect{r.x+29+248*std::clamp(t,0.,1.)-32,r.y+16-32,64,64}:CanvasRect{};}
inline CanvasRect configVoiceCursorRect(CanvasRect b){return {b.x-5,b.y-4,248,124};}
inline int configVoicePercent(int i,double x){auto r=configVoiceRailRect(i);return i>=0&&i<15&&std::isfinite(x)?int(std::lround(100*std::clamp((x-r.x-29)/248.,0.,1.))):0;}
inline CanvasRect configAudioLabelCrop(int row){return row>=0&&row<8?CanvasRect{0.,88.*row,416,56}:CanvasRect{};}
inline CanvasRect configTextLabelCrop(int row){return row>=0&&row<6?CanvasRect{0.,88.*row,416,56}:CanvasRect{};}
inline CanvasRect configFrameRect(){return knifeConfigFrame();}
inline CanvasRect configTabRect(int i){return knifeConfigTab(i);}
inline CanvasRect configSliderRect(int i){return knifeConfigAudioRow(i);}
// Stage 9: PC panel1 contains eight labels; provisional row spacing follows the text page.
// Rows 3 and 7 have no interactive control until their playback paths are implemented.
inline CanvasRect configAudioBandRect(int row){return row>=0&&row<8?CanvasRect{111.,174.+88.*row,1752,90}:CanvasRect{};}
inline CanvasRect configAudioLabelRect(int row){return row>=0&&row<8?CanvasRect{112.,192.+88.*row,416,56}:CanvasRect{};}
inline CanvasRect configAudioSliderRect(int row){return row>=0&&row<5?CanvasRect{744.,156.+88.*row,1084,80}:CanvasRect{};}
inline CanvasRect configAudioHitRect(int row){auto r=configAudioSliderRect(row);return r.w>0?CanvasRect{r.x,r.y+32,r.w,64}:CanvasRect{};}
inline CanvasRect configAudioRadioRect(int row,bool on){return row==5||row==6?CanvasRect{on?1212.:956.,176.+88.*row,232,88}:CanvasRect{};}
inline CanvasRect configAudioEndRect(int row,bool high){return row>=0&&row<5?CanvasRect{high?1640.:640.,200.+88.*row,120,40}:CanvasRect{};}
// Stage7: original PC atlas cells, anchors for text page from knife conf.rs
// (Switch logical coordinates converted to native art pixels; not PC EXE anchors).
inline CanvasRect configTextSliderRect(int row){return row>=0&&row<3?CanvasRect{744.,156.+88.*row,1084.,80.}:CanvasRect{};}
inline CanvasRect configTextRowLabelRect(int row){return row>=0&&row<6?CanvasRect{112.,192.+88.*row,416.,56.}:CanvasRect{};}
inline CanvasRect configTextRadioRect(int row,bool on){return (row==3||row==5)?CanvasRect{on?1212.:956.,176.+88.*row,232,88}:CanvasRect{};}
inline CanvasRect configRadioCrop(bool on,bool selected,bool pressed){return {on?236.:0.,selected?(pressed?0.:92.):(pressed?184.:276.),232,88};}
inline CanvasRect configLanguagePlateRect(){return {924,528,552,88};}
inline CanvasRect configLanguagePlateCrop(bool focused){return {0.,focused?0.:88.,552,88};}
inline CanvasRect configLanguageNameCrop(int lang){constexpr int rows[]={2,3,0,1};return lang>=0&&lang<4?CanvasRect{0.,88.*rows[lang],552,88}:CanvasRect{};}
inline CanvasRect configLanguageArrowRect(bool next){return {next?1472.:856.,536,72,72};}
inline CanvasRect configLanguageArrowCrop(bool next,bool pressed){return {(pressed?456.:152.)+(next?76.:0.),180,72,72};}
inline CanvasRect configTextBandRect(int row){return row>=0&&row<6?CanvasRect{111.,174.+88.*row,1752,90}:CanvasRect{};}
inline CanvasRect configBandCrop(){return {0,14,1752,90};}
inline CanvasRect configLineRect(CanvasRect band){return {92,band.y+89,1736,2};}
inline CanvasRect configEndCrop(bool high,bool focused){return {high?124.:0.,focused?0.:44.,120,40};}
inline CanvasRect configEndRect(int row,bool high){return row>=0&&row<3?CanvasRect{high?1640.:640.,200.+88.*row,120,40}:CanvasRect{};}
inline CanvasRect saveThumbnailRect(CanvasRect card){return {card.x+15,card.y+32,248,140};}
inline CanvasRect configRailCrop(bool active){return {0.,active?0.:34.,896.,34.};}
inline CanvasRect configKnobCrop(bool active){return {0.,active?0.:68.,64.,64.};}
inline CanvasRect saveFrameCrop(bool saving){return {40.,saving?16.:256.,1480.,224.};}
inline CanvasRect saveFrameDestination(CanvasRect card){return card;}
inline CanvasRect saveGridFrameCrop(bool selected,bool exists){return {selected?8.:(exists?280.:552.),12.,272.,180.};}
inline CanvasRect saveEmptyCrop(bool selected,bool exists){return {exists?0.:(selected?252.:0.),exists?144.:0.,248.,140.};}
inline CanvasRect saveDetailRect(){return {220,778,1480,196};}
// Text fields use the Switch detail order, within the existing PC-adapted
// pane. Absolute positions, typography and chapter mapping remain provisional.
inline CanvasRect saveDetailNumber(CanvasRect r){return {r.x+22,r.y+4,162,36};}
inline CanvasRect saveDetailStatus(CanvasRect r){return {r.x+190,r.y+4,710,36};}
inline CanvasRect saveDetailDate(CanvasRect r){return {r.x+910,r.y+4,r.w-932,36};}
inline CanvasRect saveDetailPreview(CanvasRect r){return {r.x+34,r.y+60,r.w-68,100};}
// Touch adaptation to the original slot-based operation; no extra footer action.
enum class SaveSlotTap {Ignore,Select,Activate};
inline constexpr SaveSlotTap saveSlotTap(int page,int selected,int slot){return page<0||page>=savePageCount||selected<0||selected>=savePageSize||slot<=page*savePageSize||slot>(page+1)*savePageSize?SaveSlotTap::Ignore:slot==page*savePageSize+selected+1?SaveSlotTap::Activate:SaveSlotTap::Select;}
inline CanvasRect saveBackRect(){return {1818,0,102,40};}
inline CanvasRect saveBookmarkRect(){return {38,880,128,72};}
inline CanvasRect saveBookmarkCrop(bool enabled,bool pressed){return {1152.,pressed?192.:(enabled?96.:0.),128.,72.};}
inline CanvasRect saveBackCrop(){return {1818,0,102,40};}
inline CanvasRect savePageRect(int page){if(page<0||page>=savePageCount)return {0,0,0,0};return {443.+195.*page,986,80,72};}
inline CanvasRect saveArrowRect(bool next){return {next?1640.:220.,996,84,84};}
inline CanvasRect saveTitleCrop(bool saving){return {0.,saving?0.:76.,1920.,76.};}
inline CanvasRect saveArrowCrop(bool next,bool highlighted){return {next?84.:0.,highlighted?84.:0.,84.,84.};}
inline CanvasRect saveNumberCrop(int page,bool current,bool pressed){if(page<0||page>=savePageCount)return {0,0,0,0};return {128.*page,pressed?192.:(current?96.:0.),80.,72.};}
inline CanvasRect historyVoiceCrop(bool active){return {active?112.:16.,32.,71.,63.};}
inline CanvasRect historyFrameCrop(bool active){return {32.,active?288.:8.,1722.,262.};}
inline CanvasRect configTabCrop(int index,bool selected,bool pressed){if(index<0||index>=5)return {0,0,0,0};return {6.+326.*index,pressed?180.:(selected?90.:0.),326.,90.};}
inline CanvasRect configToggleCrop(bool enabled,bool pressed){return {enabled?235.:0.,pressed?0.:91.,235.,91.};}
inline CanvasRect choiceButtonCrop(bool pressed){return {0.,pressed?0.:91.,604.,88.};}
inline CanvasRect configResetCrop(bool pressed){return {0.,pressed?29.:205.,608.,88.};}
// Console remaster screenshot reference (Famitsu 2022-11-03): centered reset visible border
// about x=697..1223, y=931..1009 on 1920x1080. PC atlas native cell 608x88,
// visible normal bbox (41,10)..(567,88). Not a PC EXE absolute-coordinate claim.
inline CanvasRect configResetRect(){return {656,921,608,88};}
// Touch target for the original top-right back hint; iOS-specific, no boxed footer.
// Native PC manual art; destination is a provisional centered placement.
inline CanvasRect configManualRect(){return {92,180,1736,840};}
inline CanvasRect configBackRect(){return {1696,0,208,72};}
// Extra: center the four rows in the lower content area, between the
// original title logo bottom and the footer top, not the entire canvas.
// Keep the original atlas aspect, 88px rhythm and nonoverlapping hit targets.
inline constexpr double extraMenuAreaTop=mahoyo::title_frontend::logo.y+mahoyo::title_frontend::logo.h;
inline constexpr double extraMenuAreaBottom=mahoyo::title_frontend::since.y;
inline constexpr double extraMenuCenterY=(extraMenuAreaTop+extraMenuAreaBottom)/2.,extraMenuRowStride=88.;
inline constexpr double extraMenuRowCenter(int row){return extraMenuCenterY+(row-1.5)*extraMenuRowStride;}
inline CanvasRect extraMenuDisplayRect(int row){if(row<0||row>=4)return {};constexpr double w=612.*.75,h=106.*.75;return {960.-w/2,extraMenuRowCenter(row)-h/2,w,h};}
inline CanvasRect extraMenuHitRect(int row){if(row<0||row>=4)return {};return {654.,extraMenuRowCenter(row)-44.,612.,88.};}
// Use the main title logo position throughout the Extra transition.
inline CanvasRect extraMenuLogoRect(){auto l=mahoyo::title_frontend::logo;return {double(l.x),double(l.y),double(l.w),double(l.h)};}
inline CanvasRect extraMenuCrop(int row,bool pressed){if(row<0||row>=4)return {0,0,0,0};return {0.,pressed?552.+106.*row:106.*row,612.,106.};}
// PC EXE RVA 0x10c9b0: 137x60, x=137*column, y=2/58/114.
inline CanvasRect musicControlCrop(int column,bool active,bool pressed=false){if(column<0||column>=5)return {};return {137.*column,pressed?114.:(active?58.:2.),137.,60.};}
// PC EXE X table RVA 0x2821e8, Y immediate at 0x10cb2f.
inline CanvasRect musicControlRect(int column){constexpr int xs[]={118,255,393,531,670};return column>=0&&column<5?CanvasRect{double(xs[column]),964,137,60}:CanvasRect{};}
// PC page anchors RVA 0x10c847, 1-based; narrow hit rect avoids overlapping the 124px padded source cells.
inline CanvasRect musicPageRect(int page){return page>=0&&page<3?CanvasRect{1533.+81.*page,52,80,66}:CanvasRect{};}
inline CanvasRect musicPageArrowRect(bool next){return {next?1784.:1446.,38,84,80};}
// Page art is provisional shared CG/save art, not a verified PC texture mapping.
inline CanvasRect musicPageCrop(int page,bool active,bool pressed){return page>=0&&page<3?CanvasRect{20.+77.*page,pressed?78.:(active?156.:0.),77,78}:CanvasRect{};}
inline CanvasRect musicArrowCrop(bool next,bool pressed){return {next?84.:0.,pressed?84.:0.,84,80};}
inline CanvasRect musicBarRect(){return {0,944,1920,20};} // provisional position
inline CanvasRect musicBlankCrop(){return {0,0,528,72};} // neutral original panel, no locked title disclosure
inline bool musicControlActive(int column,bool playing,bool repeat){return column==1?playing:column==2?!playing:column==4&&repeat;}
// PC unpacked EXE RVA 0x20D628: 21 signed 16-bit page counts (20 x 20, then 1).
inline constexpr int galleryPageSize=20,galleryPageCount=21,galleryGroupCount=401;
inline constexpr int galleryCellsOnPage(int page){return page<0||page>=galleryPageCount?0:page==galleryPageCount-1?1:galleryPageSize;}
inline constexpr int galleryIdAt(int page,int cell){return cell>=0&&cell<galleryCellsOnPage(page)?page*galleryPageSize+cell:-1;}
// Switch knife/cg.rs interaction reference; PC interaction has not been independently confirmed.
inline constexpr int galleryWrapPage(int page){return (page%galleryPageCount+galleryPageCount)%galleryPageCount;}
inline constexpr int galleryFocusOnPage(int page,int focus){return galleryIdAt(page,0)<0?-1:(focus>=galleryIdAt(page,0)&&focus<galleryIdAt(page,0)+galleryCellsOnPage(page)?focus:galleryIdAt(page,0));}
inline constexpr bool galleryCanOpen(int page,int focus,int group,bool unlocked){return unlocked&&group>=0&&group==focus&&galleryFocusOnPage(page,group)==group;}
// Locked card cell is the original atlas crop used by knife CG draw, not the entire padded image.
inline constexpr CanvasRect galleryLockedCrop(){return {8,8,344,197};}
inline CanvasRect galleryCardRect(int cell){if(cell<0||cell>=galleryPageSize)return {0,0,0,0};return {50.+360.*(cell%5),170.+216.*(cell/5),344,197};}
// PC grid anchor table at RVA 0x4240 + settled offsets at 0x22DCB.
// Paging/back positions are provisional touch adaptation; keep them above grid.
inline CanvasRect galleryPageRect(int page){return page>=0&&page<galleryPageCount?CanvasRect{90.+76.*page,90,76,78}:CanvasRect{};}
inline CanvasRect galleryPageArrowRect(bool next){return {next?1690.:8.,90,80,76};}
// PC original guide asset; top-right touch region is iOS adaptation.
inline constexpr CanvasRect galleryDecorationRect(int i){return i==0?CanvasRect{1352,-114,568,408}:CanvasRect{1640,168,280,912};} // knife cg.rs top-left; PC resource refs verified, placement not PC verified.
inline constexpr CanvasRect galleryGuideRect(){return {0,0,1920,40};}
inline constexpr CanvasRect galleryBackRect(){return {1818,0,102,64};}
inline CanvasRect galleryPageCrop(int page,bool current){if(page<0||page>=galleryPageCount)return {0,0,0,0};return {20.+77.*page,current?78.:156.,77.,78.};}
inline CanvasRect galleryArrowCrop(bool next,bool pressed){return {next?80.:0.,pressed?76.:0.,80.,76.};}
// PC EXE RVA 0x10cc60: display row is page*24+cell, independent of atlas crop.
inline constexpr int musicPageSize=pcMusicPageSize,musicPageCount=pcMusicPageCount,musicTrackCount=56;
inline int musicRowAt(int page,int cell){if(page<0||page>=musicPageCount||cell<0||cell>=musicPageSize)return -1;int row=page*musicPageSize+cell;return row<musicTrackCount?row:-1;}
inline int musicWrapPage(int page){return (page%musicPageCount+musicPageCount)%musicPageCount;}
inline CanvasRect musicTrackRect(int cell){if(cell<0||cell>=musicPageSize)return {0,0,0,0};return {120.+580.*(cell%3),141.+96.*(cell/3),528.,72.};}
inline constexpr int archivePageSize=12;
inline CanvasRect archiveEntryRect(int cell){if(cell<0||cell>=archivePageSize)return {0,0,0,0};return {125.+(cell%3)*570.,145.+(cell/3)*185.,530.,165.};}
inline constexpr int textChoicePageSize=6;
inline CanvasRect textChoiceRect(int cell){if(cell<0||cell>=textChoicePageSize)return {0,0,0,0};return {330.,180.+cell*116.,1260.,100.};}
inline constexpr int teatimeAtlasWidth=440,teatimeAtlasHeight=457,teatimeCellHeight=112;
inline constexpr std::string_view teatimeKeys[]={"archive","save","title","next"};
inline std::string teatimeAsset(std::string_view key,bool white){for(auto k:teatimeKeys)if(k==key)return "teatime_"+std::string(key)+(white?"_w_ja.cbg":"_b_ja.cbg");return {};}
inline CanvasRect teatimeButtonCrop(int row){return row>=0&&row<4?CanvasRect{16.,16.+double(row*teatimeCellHeight),392.,88.}:CanvasRect{};}
// Switch tea-time top-left anchors and state crops, adapted to PC canvas; rightmost 16px clipped at logical canvas edge, not PC-verified.
inline CanvasRect teatimeButtonRect(int i){constexpr int ys[]={526,638,750,872};return i>=0&&i<4?CanvasRect{1528.,double(ys[i]),392.,88.}:CanvasRect{};}
inline int teatimeStateRow(bool /*white*/,bool pressed,bool enabled,bool focused=false){return !enabled?3:pressed?0:focused?1:2;}
// Original scroll-bar crop from knife backlog.rs. PC absolute positions are not yet verified.
// Stage13: knife witch/dialog.rs and objtab.rs DIALOG. PC screen anchors not yet confirmed.
inline constexpr double gameDialogFadeSeconds(){return 15.0/60.0;} // 0.07 alpha/frame at 60 Hz (knife reference)
inline CanvasRect historyDialogFrame(){return {496.,139.79259*1080./448.,928.,336.};}
inline CanvasRect historyDialogTextRect(){return {536.,177.79259*1080./448.,848.,100.};}
inline CanvasRect historyDialogButtonRect(bool yes){return {yes?990.:756.,229.92941*1080./448.,172.,64.};}
inline CanvasRect historyDialogButtonCrop(bool yes,int state){return state>=0&&state<3?CanvasRect{172.*state,yes?0.:64.,172.,64.}:CanvasRect{};}
inline CanvasRect historyContentRect(){return {62.,100.,1858.,830.};}
inline CanvasRect historyGuideRect(){return {0.,0.,1920.,40.};}
inline CanvasRect historyBackRect(){return {1818.,0.,102.,76.};}
inline CanvasRect historyRailCrop(){return {0.,0.,44.,944.};}
inline CanvasRect historyKnobCrop(){return {44.,8.,28.,152.};}
inline CanvasRect historyRailRect(){return {1798.,0.,44.,810.};} // relative to historyContentRect
inline constexpr double historyRailReserve=62.;
inline double historyScrollProgress(double offset,double content,double viewport){return std::isfinite(offset)&&std::isfinite(content)&&std::isfinite(viewport)&&viewport>0&&content>viewport?std::clamp(offset/(content-viewport),0.,1.):1.;}
inline CanvasRect historyKnobRect(double fraction){auto r=historyRailRect();double t=std::isfinite(fraction)?std::clamp(fraction,0.,1.):0.;return {r.x+8.,r.y+8.+t*(r.h-16.-130.),28.,130.};}
inline double historyDragProgress(double y){auto r=historyRailRect();return std::isfinite(y)?std::clamp((y-r.y-8.-65.)/(r.h-16.-130.),0.,1.):0.;}
inline bool originalRailShape(double w,double h){return std::isfinite(w)&&std::isfinite(h)&&w>=64&&w<=1920&&h>=2&&h<=128&&w/h>=5;}
inline bool originalKnobShape(double w,double h){return std::isfinite(w)&&std::isfinite(h)&&w>=8&&h>=8&&w<=128&&h<=128&&w/h>=.45&&w/h<=2.2;}
inline bool originalPanelShape(double w,double h){return std::isfinite(w)&&std::isfinite(h)&&w>=128&&h>=64&&w<=1920&&h<=1080&&w/h>=1.1&&w/h<=3.5;}
inline double sliderProgress(double value,double low,double high){return std::isfinite(value)&&std::isfinite(low)&&std::isfinite(high)&&high>low?std::clamp((value-low)/(high-low),0.,1.):0.;}
}
