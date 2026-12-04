import Testing
@testable import Cicada

@Suite struct LanguageTests {
    @Test(arguments: [
        ("zh-Hans-CN", "zh-CN"), ("zh-Hans-CA", "zh-CN"), ("zh-Hant-TW", "zh-TW"),
        ("zh-TW", "zh-TW"), ("zh-HK", "zh-TW"), ("zh-CN", "zh-CN"),
        ("en-CA", "en"), ("ja-JP", "ja"), ("pt-BR", "pt"), ("az-AZ", "az"), ("az_Latn_AZ", "az"), ("AZ-az", "az"),
    ])
    func systemLanguageMapsToTranslationCode(id: String, code: String) {
        #expect(translationCode(forSystemLanguage: id) == code)
    }

    @Test func cloudFallbackRequiresAConfiguredAudioProvider() {
        #expect(Recognition.statusForUnsupportedLocale(cloudConfigured: false) == .unsupported)
        #expect(Recognition.statusForUnsupportedLocale(cloudConfigured: true) == .cloudMayBeAvailable)
    }

    @Test func cloudCandidatesDoNotChangeInstalledModels() {
        let installed: Set<String> = ["en-US"]
        #expect(Recognition.availableLocales(installed: installed, cloudActive: false) == installed)
        let available = Recognition.availableLocales(installed: installed, cloudActive: true)
        #expect(available.contains("az-AZ"))
        #expect(!installed.contains("az-AZ"))
    }

    @Test func cloudDetectionReturnsLocallyOnlyWhenTheRequiredModelIsInstalled() {
        let az = sourceLanguages.first { $0.code == "az" }!
        #expect(ListenEngine.localReturnLanguage(installed: [], awaiting: english, heard: az, fixed: nil) == nil)
        #expect(ListenEngine.localReturnLanguage(installed: ["en-US"], awaiting: english, heard: az, fixed: nil) == nil)
        #expect(ListenEngine.localReturnLanguage(installed: ["en-US"], awaiting: english, heard: az, fixed: az) == nil)
        #expect(ListenEngine.localReturnLanguage(installed: ["en-US", "az-AZ"], awaiting: english, heard: az, fixed: nil) == az)
        #expect(ListenEngine.localReturnLanguage(installed: ["en-US"], awaiting: english, heard: nil, fixed: nil) == english)
    }

    @Test func azerbaijaniIsAvailableForInputAndOutput() {
        #expect(sourceLanguages.contains { $0.locale == "az-AZ" && $0.code == "az" })
        #expect(targetLanguages.contains { $0.locale == "az" && $0.code == "az" })
        #expect(targetName("az") == "Azərbaycan dili")
        #expect(speakLocale(forLanguage: "az") == "az-AZ")
        #expect(TranslationService.englishName("az") == "Azerbaijani")
    }

    @Test func cloudTranscriptionRecognizesAzerbaijaniNamesAndLocaleTags() {
        for input in ["Azerbaijani", "azeri", "Azəri", "az-Latn", "az-AZ", "az_AZ", "az-Latn-AZ", "az_Latn_AZ", "AZ-az", "aze", "azj"] {
            #expect(CloudHearing.normalize(input, fallback: "en") == "az")
            #expect(translationCode(forSystemLanguage: input) == "az")
            #expect(speakLocale(forLanguage: input) == "az-AZ")
            #expect(VoiceCatalog.key(for: input) == "az")
        }
        #expect(CloudHearing.normalize("azb", fallback: "en") == "azb")
        #expect(CloudHearing.normalize("unknown-language", fallback: "en") == "en")
    }

    @Test func azerbaijaniTranscriptsPreserveUnicodeAndSkipSameLanguageTranslation() {
        let phrase = "Ülkər, işığı söndür və çölə çıx."
        let heard = CloudHearing.transcript(phrase, reported: "azj", hint: nil, target: "az", seconds: 4)
        #expect(heard == CloudHeard(lang: "az", original: phrase, translation: phrase))
        #expect(followSystemTarget(source: "en", systemLanguages: ["az-Latn-AZ", "en-US"]) == "az")
        #expect(followSystemTarget(source: "az", systemLanguages: ["az-Latn-AZ", "en-US"]) == "en")
    }

    @Test func azerbaijaniIsAvailableInVoicePicker() {
        #expect(VoiceCatalog.ming(for: "az-AZ").isEmpty)
        #expect(VoiceCatalog.languages.contains { $0.key == "az" && $0.title == "Azərbaycan dili" })
        #expect(VoiceCatalog.sample(for: "az") == "Hamınıza təşəkkür edirəm. Gəlin buraxılış cədvəlinə baxaq və mikrofon testlərinə kimin cavabdeh olacağını müəyyən edək.")
        #expect(VoiceCatalog.key(for: "az_AZ") == "az")
        #expect(VoiceCatalog.key(for: "AZ-az") == "az")
    }

    @Test func cjkJoinsWithoutSpaces() {
        #expect(joiner(for: "zh-CN") == "")
        #expect(joiner(for: "ja") == "")
        #expect(joiner(for: "en") == " ")
    }

    private let english = sourceLanguages.first { $0.code == "en" }!
    private let japanese = sourceLanguages.first { $0.code == "ja" }!

    @Test func detectionScoreFollowsConfidence() {
        let text = "hello there everyone"
        #expect(LanguageDetector.score(conf: 0.9, chars: text.count, text: text, lang: english) == 0.9)
        #expect(LanguageDetector.score(conf: 0.9, chars: 0, text: "", lang: english) == 0)
    }

    @Test func shortOutputCountsAsNoise() {
        #expect(LanguageDetector.score(conf: 0.9, chars: 3, text: "abc", lang: english) == 0.45)
    }

    @Test func aClipWithNextToNothingWrittenSaysNothing() {
        let zh = sourceLanguages.first { $0.code == "zh-CN" }!
        func c(_ lang: Lang, _ chars: Int, _ score: Double) -> LanguageDetector.Candidate {
            .init(lang: lang, confidence: score, chars: chars, text: "", score: score)
        }
        #expect(LanguageDetector.saysNothing([c(zh, 3, 0.09), c(english, 0, 0)]))
        #expect(LanguageDetector.saysNothing([c(zh, 2, 0.26), c(japanese, 0, 0)]))
        #expect(!LanguageDetector.saysNothing([c(zh, 7, 0.86), c(english, 0, 0)]))
        #expect(!LanguageDetector.saysNothing([c(zh, 3, 0.44), c(english, 10, 0.2)]))
        #expect(!LanguageDetector.saysNothing([c(zh, 2, 0.26)]))
    }

    @Test func cjkModelWritingLatinIsPenalised() {
        let latin = "hello there everyone"
        let native = "こんにちは皆さん"
        #expect(LanguageDetector.score(conf: 0.8, chars: latin.count, text: latin, lang: japanese) == 0.8 * 0.75)
        #expect(LanguageDetector.score(conf: 0.8, chars: native.count, text: native, lang: japanese) == 0.8)
    }
}

@Suite struct FollowSystemTests {
    @Test(arguments: [
        (["zh-Hans-CN"], "zh-CN"), (["en-US"], "en"), (["en-CA", "zh-Hans-CA"], "zh-CN"),
        (["ja-JP", "zh-Hant-TW"], "zh-TW"), (["ja-JP", "en-US"], "ja"), (["az-AZ"], "az"),
        ([String](), "zh-CN"),
    ])
    func myLanguageIsChineseWhenListed(prefs: [String], mine: String) {
        #expect(myLanguage(systemLanguages: prefs) == mine)
    }

    @Test(arguments: [["en-CA", "zh-Hans-CA"], ["zh-Hans-CN", "en-US"], ["ja-JP", "en-US"], ["en-US"]])
    func subtitlesFollowMyLanguage(prefs: [String]) {
        let mine = myLanguage(systemLanguages: prefs)
        for source in ["en", "ja", "ko", "zh-CN", nil] as [String?] where source != mine {
            #expect(followSystemTarget(source: source, systemLanguages: prefs) == mine)
        }
    }

    @Test func speakingMyLanguageTranslatesIntoTheNextOne() {
        #expect(followSystemTarget(source: "zh-CN", systemLanguages: ["en-CA", "zh-Hans-CA"]) == "en")
        #expect(followSystemTarget(source: "ja", systemLanguages: ["ja-JP", "en-US"]) == "en")
        #expect(followSystemTarget(source: "zh-CN", systemLanguages: ["zh-Hans-CN"]) == "en")
        #expect(followSystemTarget(source: "en", systemLanguages: ["en-US"]) == "zh-CN")
    }

    @Test func speakLocaleComesFromMyLanguage() {
        #expect(speakLocale(forLanguage: "zh-TW") == "zh-CN")
        #expect(speakLocale(forLanguage: "ja") == "ja-JP")
        #expect(speakLocale(forLanguage: "it") == "en-US")
    }

    @Test func likelyLanguagesPutLastThenSystemThenEnglish() {
        let locales = { (l: [Lang]) in l.map(\.locale) }
        #expect(locales(likelySourceLanguages(last: nil, systemLanguages: ["zh-Hans-CN"])) == ["zh-CN", "en-US"])
        #expect(locales(likelySourceLanguages(last: nil, systemLanguages: ["zh-Hant-TW", "en-US"])) == ["zh-CN", "en-US"])
        #expect(locales(likelySourceLanguages(last: "ja-JP", systemLanguages: ["fr-FR", "en-GB"])) == ["ja-JP", "fr-FR", "en-US"])
        #expect(locales(likelySourceLanguages(last: "xx", systemLanguages: ["it-IT"])) == ["en-US"])
    }

    @Test func autoStartsInTheMacLanguageNotEnglish() {
        let en = sourceLanguages.first { $0.code == "en" }!
        let zh = sourceLanguages.first { $0.code == "zh-CN" }!
        #expect(initialSourceLanguage(candidates: [en, zh], last: nil,
                                      systemLanguages: ["zh-Hans-CN"]) == zh)
        #expect(initialSourceLanguage(candidates: [en, zh], last: "en-US",
                                      systemLanguages: ["zh-Hans-CN"]) == en)
        #expect(initialSourceLanguage(candidates: [en], last: nil,
                                      systemLanguages: ["zh-Hans-CN"]) == en)
        let de = sourceLanguages.first { $0.code == "de" }!
        #expect(initialSourceLanguage(candidates: [de], last: "az_AZ", systemLanguages: ["az-Latn-AZ"]) == de)
    }
}
