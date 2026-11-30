#import "GeminiApp.h"
#import "GeminiClientCore.hpp"
#import <memory>
#import <string>
#import <vector>

@interface NativeAttachment : NSObject
@property (nonatomic, strong) NSString *name;
@property (nonatomic, strong) NSString *mimeType;
@property (nonatomic, strong) NSString *base64;
@property (nonatomic, strong) UIImage *thumb;
@property (nonatomic, assign) BOOL isImage;
@end

@implementation NativeAttachment
@end

@interface NativeChatItem : NSObject
@property (nonatomic, strong) NSString *role;
@property (nonatomic, strong) NSString *text;
@property (nonatomic, strong) NSArray<NativeAttachment *> *files;
@end

@implementation NativeChatItem
@end

@implementation GeminiAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    self.window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];
    GeminiViewController *vc = [[GeminiViewController alloc] init];
    self.window.rootViewController = vc;
    [self.window makeKeyAndVisible];
    return YES;
}

@end

@interface GeminiViewController () {
    std::unique_ptr<gemini_cpp::GeminiClientCore> _cppClient;
}
@property (nonatomic, strong) UIView *bgLayerView;
@property (nonatomic, strong) CAGradientLayer *gradientLayer;
@property (nonatomic, strong) UIButton *menuBtn;
@property (nonatomic, strong) UIButton *newChatBtn;
@property (nonatomic, strong) UIView *heroBox;
@property (nonatomic, strong) UIView *logoTile;
@property (nonatomic, strong) UILabel *greetingLbl;
@property (nonatomic, strong) UILabel *subtitleLbl;
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UIScrollView *filesStrip;
@property (nonatomic, strong) UIView *composerView;
@property (nonatomic, strong) UITextView *promptView;
@property (nonatomic, strong) UILabel *hintLbl;
@property (nonatomic, strong) UIButton *plusBtn;
@property (nonatomic, strong) UIButton *modelBtn;
@property (nonatomic, strong) UIButton *micBtn;
@property (nonatomic, strong) UIButton *sendBtn;

@property (nonatomic, strong) NSMutableArray<NativeAttachment *> *stagedFiles;
@property (nonatomic, strong) NSMutableArray<NativeChatItem *> *uiMessages;
@property (nonatomic, strong) NSString *modelShort;
@property (nonatomic, assign) CGFloat kbOverlap;
@property (nonatomic, assign) BOOL busy;
@end

@implementation GeminiViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    _cppClient.reset(new gemini_cpp::GeminiClientCore());

    NSString *savedKey = [[NSUserDefaults standardUserDefaults] stringForKey:@"gemini_api_key"] ?: @"";
    NSString *savedModel = [[NSUserDefaults standardUserDefaults] stringForKey:@"gemini_model_id"] ?: @"gemini-flash-lite-latest";
    NSString *savedSys = [[NSUserDefaults standardUserDefaults] stringForKey:@"gemini_sys_prompt"] ?: @"";
    self.modelShort = [[NSUserDefaults standardUserDefaults] stringForKey:@"gemini_model_short"] ?: @"FlashLite";

    _cppClient->set_api_key(std::string([savedKey UTF8String]));
    _cppClient->set_model(std::string([savedModel UTF8String]));
    _cppClient->set_system_instruction(std::string([savedSys UTF8String]));

    self.stagedFiles = [NSMutableArray array];
    self.uiMessages = [NSMutableArray array];

    [self buildBackground];
    [self buildTopButtons];
    [self buildHero];
    [self buildTable];
    [self buildComposer];
    [self bindEvents];
    [self refreshGreeting];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    self.gradientLayer.frame = self.bgLayerView.bounds;
    [self relayoutAll];
}

- (UIStatusBarStyle)preferredStatusBarStyle {
    return UIStatusBarStyleLightContent;
}

- (void)buildBackground {
    self.view.backgroundColor = [UIColor colorWithRed:0.04 green:0.20 blue:0.19 alpha:1.0];
    self.bgLayerView = [[UIView alloc] initWithFrame:self.view.bounds];
    self.bgLayerView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.view addSubview:self.bgLayerView];

    self.gradientLayer = [CAGradientLayer layer];
    self.gradientLayer.frame = self.bgLayerView.bounds;
    self.gradientLayer.colors = @[
        (id)[UIColor colorWithRed:0.09 green:0.38 blue:0.35 alpha:0.65].CGColor,
        (id)[UIColor colorWithRed:0.03 green:0.15 blue:0.14 alpha:0.98].CGColor
    ];
    self.gradientLayer.startPoint = CGPointMake(0.5, 0.2);
    self.gradientLayer.endPoint = CGPointMake(0.5, 1.0);
    [self.bgLayerView.layer addSublayer:self.gradientLayer];

    CGFloat w = MAX(self.view.bounds.size.width, 768.0);
    CGFloat h = MAX(self.view.bounds.size.height, 1024.0);
    for (int r = 0; r < 11; r++) {
        for (int c = 0; c < 7; c++) {
            CGFloat dx = (r % 2 == 1) ? 28.0 : 0.0;
            UILabel *star = [[UILabel alloc] initWithFrame:CGRectMake(c * (w / 7.0) + dx, r * (h / 11.0) + 20.0, 52.0, 52.0)];
            star.text = @"✳";
            star.font = [UIFont systemFontOfSize:34.0 weight:UIFontWeightLight];
            star.textColor = [UIColor colorWithWhite:1.0 alpha:0.045];
            star.textAlignment = NSTextAlignmentCenter;
            star.userInteractionEnabled = NO;
            [self.bgLayerView addSubview:star];
        }
    }
}

- (UIButton *)circleBtn:(NSString *)title size:(CGFloat)sz {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    [b setTitle:title forState:UIControlStateNormal];
    [b setTitleColor:[UIColor colorWithRed:0.38 green:0.86 blue:0.65 alpha:1.0] forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont systemFontOfSize:sz weight:UIFontWeightMedium];
    b.backgroundColor = [UIColor colorWithRed:0.05 green:0.22 blue:0.25 alpha:0.85];
    b.layer.cornerRadius = 22.0;
    b.layer.borderWidth = 1.0;
    b.layer.borderColor = [UIColor colorWithRed:0.25 green:0.55 blue:0.65 alpha:0.45].CGColor;
    return b;
}

- (void)buildTopButtons {
    self.menuBtn = [self circleBtn:@"☰" size:20.0];
    [self.menuBtn addTarget:self action:@selector(openSettings) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.menuBtn];

    self.newChatBtn = [self circleBtn:@"✎" size:20.0];
    [self.newChatBtn addTarget:self action:@selector(resetChat) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.newChatBtn];
}

- (UIImage *)rainbowMarkImage:(CGSize)sz {
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    CGPoint center = CGPointMake(sz.width * 0.5, sz.height * 0.5);
    CGFloat radius = MIN(sz.width, sz.height) * 0.36;
    NSArray<UIColor *> *palette = @[
        [UIColor colorWithRed:0.95 green:0.26 blue:0.21 alpha:1.0],
        [UIColor colorWithRed:1.00 green:0.60 blue:0.00 alpha:1.0],
        [UIColor colorWithRed:0.98 green:0.82 blue:0.10 alpha:1.0],
        [UIColor colorWithRed:0.30 green:0.78 blue:0.35 alpha:1.0],
        [UIColor colorWithRed:0.10 green:0.72 blue:0.65 alpha:1.0],
        [UIColor colorWithRed:0.16 green:0.52 blue:0.96 alpha:1.0],
        [UIColor colorWithRed:0.42 green:0.32 blue:0.92 alpha:1.0],
        [UIColor colorWithRed:0.85 green:0.24 blue:0.62 alpha:1.0]
    ];
    CGContextSetLineWidth(ctx, 3.2);
    CGContextSetLineCap(ctx, kCGLineCapRound);
    NSUInteger count = palette.count;
    for (NSUInteger i = 0; i < count; i++) {
        CGFloat ang = (CGFloat)i * (2.0 * M_PI / (CGFloat)count) - M_PI_2;
        CGContextSetStrokeColorWithColor(ctx, palette[i].CGColor);
        CGContextMoveToPoint(ctx, center.x, center.y);
        CGContextAddLineToPoint(ctx, center.x + cos(ang) * radius, center.y + sin(ang) * radius);
        CGContextStrokePath(ctx);
    }
    UIImage *out = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return out;
}

- (void)buildHero {
    self.heroBox = [[UIView alloc] initWithFrame:CGRectZero];
    self.heroBox.userInteractionEnabled = NO;
    [self.view addSubview:self.heroBox];

    self.logoTile = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 76, 76)];
    self.logoTile.backgroundColor = [UIColor colorWithWhite:0.96 alpha:1.0];
    self.logoTile.layer.cornerRadius = 19.0;
    self.logoTile.layer.shadowColor = [UIColor blackColor].CGColor;
    self.logoTile.layer.shadowOpacity = 0.25;
    self.logoTile.layer.shadowRadius = 10.0;
    self.logoTile.layer.shadowOffset = CGSizeMake(0, 4);

    UIImageView *mark = [[UIImageView alloc] initWithFrame:self.logoTile.bounds];
    mark.image = [self rainbowMarkImage:CGSizeMake(76, 76)];
    [self.logoTile addSubview:mark];
    [self.heroBox addSubview:self.logoTile];

    self.greetingLbl = [[UILabel alloc] initWithFrame:CGRectZero];
    self.greetingLbl.text = @"Good evening";
    if (@available(iOS 13.0, *)) {
        UIFontDescriptor *desc = [[UIFont systemFontOfSize:34 weight:UIFontWeightBold].fontDescriptor fontDescriptorWithDesign:UIFontDescriptorSystemDesignSerif];
        self.greetingLbl.font = desc ? [UIFont fontWithDescriptor:desc size:34] : [UIFont boldSystemFontOfSize:34];
    } else {
        self.greetingLbl.font = [UIFont fontWithName:@"Georgia-Bold" size:34] ?: [UIFont boldSystemFontOfSize:34];
    }
    self.greetingLbl.textColor = [UIColor whiteColor];
    self.greetingLbl.textAlignment = NSTextAlignmentCenter;
    [self.heroBox addSubview:self.greetingLbl];

    self.subtitleLbl = [[UILabel alloc] initWithFrame:CGRectZero];
    self.subtitleLbl.text = @"What would you like to learn today?";
    self.subtitleLbl.font = [UIFont systemFontOfSize:16 weight:UIFontWeightRegular];
    self.subtitleLbl.textColor = [UIColor colorWithWhite:1.0 alpha:0.86];
    self.subtitleLbl.textAlignment = NSTextAlignmentCenter;
    [self.heroBox addSubview:self.subtitleLbl];
}

- (void)buildTable {
    self.tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.tableView.backgroundColor = [UIColor clearColor];
    self.tableView.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.tableView.delegate = self;
    self.tableView.dataSource = self;
    self.tableView.hidden = YES;
    self.tableView.keyboardDismissMode = UIScrollViewKeyboardDismissModeInteractive;
    [self.view addSubview:self.tableView];
}

- (void)buildComposer {
    self.filesStrip = [[UIScrollView alloc] initWithFrame:CGRectZero];
    self.filesStrip.showsHorizontalScrollIndicator = NO;
    self.filesStrip.hidden = YES;
    [self.view addSubview:self.filesStrip];

    self.composerView = [[UIView alloc] initWithFrame:CGRectZero];
    self.composerView.backgroundColor = [UIColor colorWithRed:0.08 green:0.34 blue:0.31 alpha:0.88];
    self.composerView.layer.cornerRadius = 26.0;
    self.composerView.layer.borderWidth = 1.0;
    self.composerView.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.15].CGColor;
    [self.view addSubview:self.composerView];

    self.promptView = [[UITextView alloc] initWithFrame:CGRectZero];
    self.promptView.backgroundColor = [UIColor clearColor];
    self.promptView.textColor = [UIColor whiteColor];
    self.promptView.font = [UIFont systemFontOfSize:17.0];
    self.promptView.delegate = self;
    [self.composerView addSubview:self.promptView];

    self.hintLbl = [[UILabel alloc] initWithFrame:CGRectMake(5, 7, 220, 22)];
    self.hintLbl.text = @"Ask anything...";
    self.hintLbl.font = [UIFont systemFontOfSize:17.0];
    self.hintLbl.textColor = [UIColor colorWithWhite:1.0 alpha:0.60];
    [self.promptView addSubview:self.hintLbl];

    self.plusBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.plusBtn setTitle:@"+" forState:UIControlStateNormal];
    [self.plusBtn setTitleColor:[UIColor colorWithWhite:1.0 alpha:0.85] forState:UIControlStateNormal];
    self.plusBtn.titleLabel.font = [UIFont systemFontOfSize:28.0 weight:UIFontWeightLight];
    [self.plusBtn addTarget:self action:@selector(pickAttachments) forControlEvents:UIControlEventTouchUpInside];
    [self.composerView addSubview:self.plusBtn];

    self.modelBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.modelBtn setTitle:[NSString stringWithFormat:@"%@ ⌄", self.modelShort] forState:UIControlStateNormal];
    [self.modelBtn setTitleColor:[UIColor colorWithWhite:1.0 alpha:0.90] forState:UIControlStateNormal];
    self.modelBtn.titleLabel.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightMedium];
    self.modelBtn.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
    [self.modelBtn addTarget:self action:@selector(chooseModel) forControlEvents:UIControlEventTouchUpInside];
    [self.composerView addSubview:self.modelBtn];

    self.micBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.micBtn setTitle:@"🎙" forState:UIControlStateNormal];
    self.micBtn.titleLabel.font = [UIFont systemFontOfSize:19.0];
    [self.micBtn addTarget:self action:@selector(focusInput) forControlEvents:UIControlEventTouchUpInside];
    [self.composerView addSubview:self.micBtn];

    self.sendBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.sendBtn setTitle:@"↑" forState:UIControlStateNormal];
    [self.sendBtn setTitleColor:[UIColor colorWithRed:0.03 green:0.18 blue:0.14 alpha:1.0] forState:UIControlStateNormal];
    self.sendBtn.titleLabel.font = [UIFont systemFontOfSize:20.0 weight:UIFontWeightBold];
    self.sendBtn.backgroundColor = [UIColor colorWithRed:0.24 green:0.82 blue:0.58 alpha:1.0];
    self.sendBtn.layer.cornerRadius = 19.0;
    [self.sendBtn addTarget:self action:@selector(sendMessage) forControlEvents:UIControlEventTouchUpInside];
    [self.composerView addSubview:self.sendBtn];
}

- (void)relayoutAll {
    CGFloat w = self.view.bounds.size.width;
    CGFloat h = self.view.bounds.size.height;
    CGFloat topPad = 24.0;
    CGFloat botPad = 14.0;
    if (@available(iOS 11.0, *)) {
        if (self.view.safeAreaInsets.top > 0) topPad = self.view.safeAreaInsets.top + 6.0;
        if (self.view.safeAreaInsets.bottom > 0) botPad = self.view.safeAreaInsets.bottom + 6.0;
    }

    self.menuBtn.frame = CGRectMake(16.0, topPad, 44.0, 44.0);
    self.newChatBtn.frame = CGRectMake(w - 60.0, topPad, 44.0, 44.0);

    CGFloat cw = MIN(w - 32.0, 740.0);
    CGFloat cx = (w - cw) * 0.5;
    CGFloat compH = 104.0;
    CGFloat bottomSpace = (self.kbOverlap > 0) ? (self.kbOverlap + 8.0) : botPad;
    CGFloat compY = h - compH - bottomSpace;

    self.composerView.frame = CGRectMake(cx, compY, cw, compH);
    self.promptView.frame = CGRectMake(14.0, 10.0, cw - 28.0, 38.0);

    CGFloat barY = compH - 46.0;
    self.plusBtn.frame = CGRectMake(12.0, barY - 2.0, 36.0, 36.0);
    self.modelBtn.frame = CGRectMake(56.0, barY + 1.0, 130.0, 32.0);
    self.sendBtn.frame = CGRectMake(cw - 50.0, barY - 2.0, 38.0, 38.0);
    self.micBtn.frame = CGRectMake(cw - 92.0, barY - 1.0, 36.0, 36.0);

    CGFloat stripY = compY - 78.0;
    self.filesStrip.frame = CGRectMake(cx, stripY, cw, 70.0);

    CGFloat topY = topPad + 54.0;
    CGFloat botY = (self.filesStrip.hidden ? compY : stripY) - 10.0;
    CGFloat midH = MAX(botY - topY, 120.0);

    self.tableView.frame = CGRectMake(cx, topY, cw, midH);

    CGFloat heroH = 180.0;
    CGFloat heroY = topY + MAX((midH - heroH) * 0.36, 10.0);
    self.heroBox.frame = CGRectMake(cx, heroY, cw, heroH);
    self.logoTile.frame = CGRectMake((cw - 76.0) * 0.5, 0.0, 76.0, 76.0);
    self.greetingLbl.frame = CGRectMake(0.0, 92.0, cw, 44.0);
    self.subtitleLbl.frame = CGRectMake(0.0, 140.0, cw, 24.0);
}

- (void)bindEvents {
    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(hideKeyboard)];
    tap.cancelsTouchesInView = NO;
    [self.bgLayerView addGestureRecognizer:tap];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(keyboardChanged:) name:UIKeyboardWillChangeFrameNotification object:nil];
}

- (void)keyboardChanged:(NSNotification *)n {
    CGRect endRect = [n.userInfo[UIKeyboardFrameEndUserInfoKey] CGRectValue];
    CGRect localRect = [self.view convertRect:endRect fromView:nil];
    self.kbOverlap = MAX(0.0, self.view.bounds.size.height - localRect.origin.y);
    [UIView animateWithDuration:0.25 animations:^{
        [self relayoutAll];
    }];
}

- (void)hideKeyboard {
    [self.promptView resignFirstResponder];
}

- (void)focusInput {
    [self.promptView becomeFirstResponder];
}

- (void)refreshGreeting {
    NSInteger hr = [[NSCalendar currentCalendar] component:NSCalendarUnitHour fromDate:[NSDate date]];
    if (hr >= 5 && hr < 12) {
        self.greetingLbl.text = @"Good morning";
    } else if (hr >= 12 && hr < 18) {
        self.greetingLbl.text = @"Good afternoon";
    } else {
        self.greetingLbl.text = @"Good evening";
    }
}

- (void)textViewDidChange:(UITextView *)textView {
    self.hintLbl.hidden = (textView.text.length > 0);
}

- (void)pickAttachments {
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"Kẹp nhiều ảnh & tệp"
                                                                   message:@"Chọn ảnh hoặc tệp tài liệu để gửi"
                                                            preferredStyle:UIAlertControllerStyleActionSheet];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Thư viện ảnh" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        UIImagePickerController *picker = [[UIImagePickerController alloc] init];
        picker.sourceType = UIImagePickerControllerSourceTypePhotoLibrary;
        picker.delegate = self;
        [self presentViewController:picker animated:YES completion:nil];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Chọn nhiều ảnh / tệp" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        NSArray *utis = @[@"public.item", @"public.data", @"public.content", @"public.image", @"com.adobe.pdf", @"public.text"];
        UIDocumentPickerViewController *dp = [[UIDocumentPickerViewController alloc] initWithDocumentTypes:utis inMode:UIDocumentPickerModeImport];
        if (@available(iOS 11.0, *)) dp.allowsMultipleSelection = YES;
        dp.delegate = self;
        [self presentViewController:dp animated:YES completion:nil];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Huỷ" style:UIAlertActionStyleCancel handler:nil]];
    if (sheet.popoverPresentationController) {
        sheet.popoverPresentationController.sourceView = self.plusBtn;
        sheet.popoverPresentationController.sourceRect = self.plusBtn.bounds;
    }
    [self presentViewController:sheet animated:YES completion:nil];
}

- (void)imagePickerController:(UIImagePickerController *)picker didFinishPickingMediaWithInfo:(NSDictionary<UIImagePickerControllerInfoKey,id> *)info {
    UIImage *img = info[UIImagePickerControllerOriginalImage];
    if (img) {
        NSData *jpg = UIImageJPEGRepresentation(img, 0.85);
        NativeAttachment *item = [[NativeAttachment alloc] init];
        item.name = [NSString stringWithFormat:@"IMG_%ld.jpg", (long)[[NSDate date] timeIntervalSince1970]];
        item.mimeType = @"image/jpeg";
        item.base64 = [jpg base64EncodedStringWithOptions:0];
        item.thumb = img;
        item.isImage = YES;
        [self.stagedFiles addObject:item];
        [self redrawFilesStrip];
    }
    [picker dismissViewControllerAnimated:YES completion:nil];
}

- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    for (NSURL *u in urls) {
        BOOL ok = [u startAccessingSecurityScopedResource];
        NSData *raw = [NSData dataWithContentsOfURL:u];
        if (ok) [u stopAccessingSecurityScopedResource];
        if (!raw) continue;

        std::string fname([u.lastPathComponent ? u.lastPathComponent.UTF8String : "file"]);
        std::string mime = gemini_cpp::GeminiClientCore::guess_mime_from_filename(fname);

        NativeAttachment *item = [[NativeAttachment alloc] init];
        item.name = [NSString stringWithUTF8String:fname.c_str()];
        item.mimeType = [NSString stringWithUTF8String:mime.c_str()];
        item.base64 = [raw base64EncodedStringWithOptions:0];
        item.isImage = [item.mimeType hasPrefix:@"image/"];
        if (item.isImage) item.thumb = [UIImage imageWithData:raw];
        [self.stagedFiles addObject:item];
    }
    [self redrawFilesStrip];
}

- (void)redrawFilesStrip {
    for (UIView *v in [self.filesStrip.subviews copy]) [v removeFromSuperview];
    self.filesStrip.hidden = (self.stagedFiles.count == 0);
    [self relayoutAll];
    if (self.stagedFiles.count == 0) return;

    CGFloat x = 0.0;
    for (NSInteger i = 0; i < (NSInteger)self.stagedFiles.count; i++) {
        NativeAttachment *att = self.stagedFiles[i];
        UIView *box = [[UIView alloc] initWithFrame:CGRectMake(x, 2.0, 66.0, 66.0)];
        box.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.15];
        box.layer.cornerRadius = 14.0;
        box.layer.masksToBounds = YES;

        if (att.isImage && att.thumb) {
            UIImageView *iv = [[UIImageView alloc] initWithFrame:box.bounds];
            iv.image = att.thumb;
            iv.contentMode = UIViewContentModeScaleAspectFill;
            [box addSubview:iv];
        } else {
            UILabel *ext = [[UILabel alloc] initWithFrame:CGRectMake(4.0, 12.0, 58.0, 18.0)];
            ext.text = att.name.pathExtension.uppercaseString.length ? att.name.pathExtension.uppercaseString : @"FILE";
            ext.font = [UIFont boldSystemFontOfSize:11.0];
            ext.textColor = [UIColor colorWithRed:0.35 green:0.90 blue:0.68 alpha:1.0];
            ext.textAlignment = NSTextAlignmentCenter;
            [box addSubview:ext];

            UILabel *nm = [[UILabel alloc] initWithFrame:CGRectMake(4.0, 32.0, 58.0, 26.0)];
            nm.text = att.name;
            nm.font = [UIFont systemFontOfSize:10.0];
            nm.textColor = [UIColor whiteColor];
            nm.textAlignment = NSTextAlignmentCenter;
            nm.numberOfLines = 2;
            [box addSubview:nm];
        }

        UIButton *rm = [UIButton buttonWithType:UIButtonTypeSystem];
        rm.frame = CGRectMake(44.0, 3.0, 19.0, 19.0);
        [rm setTitle:@"×" forState:UIControlStateNormal];
        [rm setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        rm.titleLabel.font = [UIFont boldSystemFontOfSize:13.0];
        rm.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.75];
        rm.layer.cornerRadius = 9.5;
        rm.tag = i;
        [rm addTarget:self action:@selector(removeStagedFile:) forControlEvents:UIControlEventTouchUpInside];
        [box addSubview:rm];

        [self.filesStrip addSubview:box];
        x += 76.0;
    }
    self.filesStrip.contentSize = CGSizeMake(MAX(x, 1.0), 70.0);
}

- (void)removeStagedFile:(UIButton *)sender {
    NSInteger idx = sender.tag;
    if (idx >= 0 && idx < (NSInteger)self.stagedFiles.count) {
        [self.stagedFiles removeObjectAtIndex:idx];
        [self redrawFilesStrip];
    }
}

- (void)chooseModel {
    UIAlertController *ac = [UIAlertController alertControllerWithTitle:@"Choose a model" message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    NSArray *list = @[
        @{@"short": @"FlashLite", @"id": @"gemini-flash-lite-latest"},
        @{@"short": @"Flash", @"id": @"gemini-flash-latest"},
        @{@"short": @"3.8 Flash", @"id": @"gemini-3.8-flash"},
        @{@"short": @"3.6 Flash", @"id": @"gemini-3.6-flash"}
    ];
    for (NSDictionary *item in list) {
        [ac addAction:[UIAlertAction actionWithTitle:item[@"short"] style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            self.modelShort = item[@"short"];
            self->_cppClient->set_model(std::string([item[@"id"] UTF8String]));
            [[NSUserDefaults standardUserDefaults] setObject:item[@"id"] forKey:@"gemini_model_id"];
            [[NSUserDefaults standardUserDefaults] setObject:self.modelShort forKey:@"gemini_model_short"];
            [self.modelBtn setTitle:[NSString stringWithFormat:@"%@ ⌄", self.modelShort] forState:UIControlStateNormal];
        }]];
    }
    [ac addAction:[UIAlertAction actionWithTitle:@"Huỷ" style:UIAlertActionStyleCancel handler:nil]];
    if (ac.popoverPresentationController) {
        ac.popoverPresentationController.sourceView = self.modelBtn;
        ac.popoverPresentationController.sourceRect = self.modelBtn.bounds;
    }
    [self presentViewController:ac animated:YES completion:nil];
}

- (void)openSettings {
    NSString *curKey = [NSString stringWithUTF8String:_cppClient->api_key().c_str()];
    NSString *curSys = [NSString stringWithUTF8String:_cppClient->system_instruction().c_str()];

    UIAlertController *ac = [UIAlertController alertControllerWithTitle:@"Gemini C++ Client"
                                                                message:@"Nhập Gemini API Key (AIza...)"
                                                         preferredStyle:UIAlertControllerStyleAlert];
    [ac addTextFieldWithConfigurationHandler:^(UITextField *tf) {
        tf.placeholder = @"AIza...";
        tf.text = curKey;
        tf.secureTextEntry = YES;
    }];
    [ac addTextFieldWithConfigurationHandler:^(UITextField *tf) {
        tf.placeholder = @"System instruction (tuỳ chọn)";
        tf.text = curSys;
    }];
    [ac addAction:[UIAlertAction actionWithTitle:@"Lưu" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        NSString *k = ac.textFields[0].text ?: @"";
        NSString *s = ac.textFields[1].text ?: @"";
        self->_cppClient->set_api_key(std::string([k UTF8String]));
        self->_cppClient->set_system_instruction(std::string([s UTF8String]));
        [[NSUserDefaults standardUserDefaults] setObject:k forKey:@"gemini_api_key"];
        [[NSUserDefaults standardUserDefaults] setObject:s forKey:@"gemini_sys_prompt"];
    }]];
    [ac addAction:[UIAlertAction actionWithTitle:@"Huỷ" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:ac animated:YES completion:nil];
}

- (void)resetChat {
    _cppClient->clear_history();
    [self.uiMessages removeAllObjects];
    [self.stagedFiles removeAllObjects];
    self.promptView.text = @"";
    self.hintLbl.hidden = NO;
    self.heroBox.hidden = NO;
    self.tableView.hidden = YES;
    [self.tableView reloadData];
    [self redrawFilesStrip];
}

- (void)sendMessage {
    if (self.busy) return;
    [self hideKeyboard];

    NSString *text = [self.promptView.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (text.length == 0 && self.stagedFiles.count == 0) return;

    std::vector<gemini_cpp::Attachment> cppAtts;
    for (NativeAttachment *att in self.stagedFiles) {
        gemini_cpp::Attachment ca;
        ca.filename = std::string([att.name UTF8String]);
        ca.mime_type = std::string([att.mimeType UTF8String]);
        ca.base64_data = std::string([att.base64 UTF8String]);
        ca.is_image = (att.isImage == YES);
        cppAtts.push_back(std::move(ca));
    }

    std::string cppText = std::string([text UTF8String]);
    _cppClient->append_user_message(cppText, cppAtts);

    NativeChatItem *uiItem = [[NativeChatItem alloc] init];
    uiItem.role = @"user";
    uiItem.text = text;
    uiItem.files = [self.stagedFiles copy];
    [self.uiMessages addObject:uiItem];

    self.promptView.text = @"";
    self.hintLbl.hidden = NO;
    [self.stagedFiles removeAllObjects];
    [self redrawFilesStrip];

    self.heroBox.hidden = YES;
    self.tableView.hidden = NO;
    [self.tableView reloadData];
    [self scrollBottom];

    if (_cppClient->api_key().empty()) {
        NativeChatItem *warn = [[NativeChatItem alloc] init];
        warn.role = @"model";
        warn.text = @"Chưa có API Key. Bấm ☰ góc trên trái để dán Gemini API Key.";
        [self.uiMessages addObject:warn];
        [self.tableView reloadData];
        [self scrollBottom];
        return;
    }

    NSString *endpoint = [NSString stringWithUTF8String:_cppClient->build_endpoint_url().c_str()];
    std::string reqJson = _cppClient->build_request_json();
    NSData *bodyData = [NSData dataWithBytes:reqJson.data() length:reqJson.size()];

    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:endpoint]];
    req.HTTPMethod = @"POST";
    [req setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    req.HTTPBody = bodyData;

    self.busy = YES;
    __weak typeof(self) weakSelf = self;
    NSURLSessionDataTask *task = [[NSURLSession sharedSession] dataTaskWithRequest:req completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        dispatch_async(dispatch_get_main_queue(), ^{
            __strong typeof(weakSelf) strongSelf = weakSelf;
            if (!strongSelf) return;
            strongSelf.busy = NO;

            NSString *reply = @"Không có phản hồi.";
            if (err) {
                reply = [NSString stringWithFormat:@"Lỗi mạng: %@", err.localizedDescription];
            } else if (data) {
                std::string raw(reinterpret_cast<const char *>(data.bytes), data.length);
                std::string parsed = gemini_cpp::GeminiClientCore::parse_response_json(raw, nullptr);
                strongSelf->_cppClient->append_model_message(parsed);
                reply = [NSString stringWithUTF8String:parsed.c_str()] ?: reply;
            }

            NativeChatItem *botItem = [[NativeChatItem alloc] init];
            botItem.role = @"model";
            botItem.text = reply;
            [strongSelf.uiMessages addObject:botItem];
            [strongSelf.tableView reloadData];
            [strongSelf scrollBottom];
        });
    }];
    [task resume];
}

- (void)scrollBottom {
    if (self.uiMessages.count == 0) return;
    NSIndexPath *idx = [NSIndexPath indexPathForRow:(NSInteger)self.uiMessages.count - 1 inSection:0];
    [self.tableView scrollToRowAtIndexPath:idx atScrollPosition:UITableViewScrollPositionBottom animated:YES];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return (NSInteger)self.uiMessages.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *reuseId = @"CppChatCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:reuseId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:reuseId];
        cell.backgroundColor = [UIColor clearColor];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        cell.textLabel.numberOfLines = 0;
        cell.textLabel.font = [UIFont systemFontOfSize:15.0];
        cell.detailTextLabel.numberOfLines = 0;
        cell.detailTextLabel.font = [UIFont systemFontOfSize:12.0];
    }
    NativeChatItem *m = self.uiMessages[indexPath.row];
    BOOL isUser = [m.role isEqualToString:@"user"];
    cell.textLabel.textColor = isUser ? [UIColor colorWithRed:0.45 green:0.95 blue:0.74 alpha:1.0] : [UIColor whiteColor];
    cell.textLabel.text = [NSString stringWithFormat:@"%@: %@", isUser ? @"Bạn" : @"Gemini", m.text.length ? m.text : @"[Tệp đính kèm]"];

    if (m.files.count > 0) {
        NSMutableArray *names = [NSMutableArray array];
        for (NativeAttachment *f in m.files) [names addObject:f.name];
        cell.detailTextLabel.textColor = [UIColor colorWithWhite:1.0 alpha:0.72];
        cell.detailTextLabel.text = [NSString stringWithFormat:@"📎 %lu tệp: %@", (unsigned long)m.files.count, [names componentsJoinedByString:@", "]];
    } else {
        cell.detailTextLabel.text = nil;
    }
    return cell;
}

@end

int main(int argc, char * argv[]) {
    @autoreleasepool {
        return UIApplicationMain(argc, argv, nil, NSStringFromClass([GeminiAppDelegate class]));
    }
}
