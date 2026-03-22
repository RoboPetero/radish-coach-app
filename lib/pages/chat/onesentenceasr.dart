import 'dart:async';
import 'dart:io';

import 'package:asr_plugin/onesentence_plugin.dart';
import 'common.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_sound/flutter_sound.dart';
import 'package:permission_handler/permission_handler.dart';

class OneSentenceASRView extends StatefulWidget {
  const OneSentenceASRView({super.key});

  @override
  State<OneSentenceASRView> createState() => _OneSentenceASRViewState();
}

class _OneSentenceASRViewState extends State<OneSentenceASRView> {
  final _eng_service_type = [
    CommonModel(OneSentenceASRParams.ENGINE_8K_ZH, "涓枃鐢佃瘽閫氱敤"),
    CommonModel(OneSentenceASRParams.ENGINE_8K_EN, "鑻辨枃鐢佃瘽閫氱敤"),
    CommonModel(OneSentenceASRParams.ENGINE_16K_ZH, "涓枃閫氱敤"),
    CommonModel(OneSentenceASRParams.ENGINE_16K_ZH_PY, "涓嫳绮?),
    CommonModel(OneSentenceASRParams.ENGINE_16K_ZH_MEDICAL, "涓枃鍖荤枟"),
    CommonModel(OneSentenceASRParams.ENGINE_16K_EN, "鑻辫"),
    CommonModel(OneSentenceASRParams.ENGINE_16K_YUE, "绮よ"),
    CommonModel(OneSentenceASRParams.ENGINE_16K_JA, "鏃ヨ"),
    CommonModel(OneSentenceASRParams.ENGINE_16K_KO, "闊╄"),
    CommonModel(OneSentenceASRParams.ENGINE_16K_VI, "瓒婂崡璇?),
    CommonModel(OneSentenceASRParams.ENGINE_16K_MS, "椹潵璇?),
    CommonModel(OneSentenceASRParams.ENGINE_16K_ID, "鍗板害灏艰タ浜氳"),
    CommonModel(OneSentenceASRParams.ENGINE_16K_FIL, "鑿插緥瀹捐"),
    CommonModel(OneSentenceASRParams.ENGINE_16K_TH, "娉拌"),
    CommonModel(OneSentenceASRParams.ENGINE_16K_PT, "钁¤悇鐗欒"),
    CommonModel(OneSentenceASRParams.ENGINE_16K_TR, "鍦熻€冲叾璇?),
    CommonModel(OneSentenceASRParams.ENGINE_16K_AR, "闃挎媺浼"),
    CommonModel(OneSentenceASRParams.ENGINE_16K_ES, "瑗跨彮鐗欒"),
    CommonModel(OneSentenceASRParams.ENGINE_16K_HI, "鍗板湴璇?),
    CommonModel(OneSentenceASRParams.ENGINE_16K_ZH_DIALECT, "澶氭柟瑷€"),
  ];

  final _voice_format = [
    CommonModel(OneSentenceASRParams.FORMAT_WAV, "wav"),
    CommonModel(OneSentenceASRParams.FORMAT_PCM, "pcm"),
    CommonModel(OneSentenceASRParams.FORMAT_OGG_OPUS, "ogg-opus"),
    CommonModel(OneSentenceASRParams.FORMAT_SPEEX, "speex"),
    CommonModel(OneSentenceASRParams.FORMAT_SILK, "silk"),
    CommonModel(OneSentenceASRParams.FORMAT_MP3, "mp3"),
    CommonModel(OneSentenceASRParams.FORMAT_M4A, "m4a"),
    CommonModel(OneSentenceASRParams.FORMAT_AAC, "aac"),
    CommonModel(OneSentenceASRParams.FORMAT_AMR, "amr"),
  ];

  final _word_info = [
    CommonModel(-1, "-"),
    CommonModel(OneSentenceASRParams.WORD_INFO_MODE_0, "涓嶆樉绀?),
    CommonModel(OneSentenceASRParams.WORD_INFO_MODE_1, "鏄剧ず锛屼笉鍖呭惈鏍囩偣鏃堕棿鎴?),
    CommonModel(OneSentenceASRParams.WORD_INFO_MODE_2, "鏄剧ず锛屽寘鍚爣鐐规椂闂存埑"),
  ];

  final _filter_dirty = [
    CommonModel(-1, "-"),
    CommonModel(OneSentenceASRParams.FILTER_DIRTY_MODE_0, "涓嶈繃婊よ剰璇?),
    CommonModel(OneSentenceASRParams.FILTER_DIRTY_MODE_1, "杩囨护鑴忚瘝"),
    CommonModel(OneSentenceASRParams.FILTER_DIRTY_MODE_2, "灏嗚剰璇嶆浛鎹负 * ")
  ];
  final _filter_modal = [
    CommonModel(-1, "-"),
    CommonModel(OneSentenceASRParams.FILTER_MODAL_MODE_0, "涓嶈繃婊よ姘旇瘝"),
    CommonModel(OneSentenceASRParams.FILTER_MODAL_MODE_1, "閮ㄥ垎杩囨护"),
    CommonModel(OneSentenceASRParams.FILTER_MODAL_MODE_2, "涓ユ牸杩囨护")
  ];
  final _filter_punc = [
    CommonModel(-1, "-"),
    CommonModel(OneSentenceASRParams.FILTER_PUNC_MODE_0, "涓嶈繃婊ゆ爣鐐圭鍙?),
    CommonModel(OneSentenceASRParams.FILTER_PUNC_MODE_1, "杩囨护鍙ユ湯鏍囩偣"),
    CommonModel(OneSentenceASRParams.FILTER_PUNC_MODE_2, "杩囨护鎵€鏈夋爣鐐?)
  ];
  final _convert_num_mode = [
    CommonModel(-1, "-"),
    CommonModel(OneSentenceASRParams.CONVERT_NUM_NODE_0, "涓嶈浆鎹紝鐩存帴杈撳嚭涓枃鏁板瓧"),
    CommonModel(OneSentenceASRParams.CONVERT_NUM_NODE_1, "鏍规嵁鍦烘櫙鏅鸿兘杞崲涓洪樋鎷変集鏁板瓧")
  ];
  final _reinforce_hotword = [
    CommonModel(-1, "-"),
    CommonModel(OneSentenceASRParams.REINFORCE_HOTWORD_MODE_0, "鍏抽棴鐑瘝澧炲己鍔熻兘"),
    CommonModel(OneSentenceASRParams.REINFORCE_HOTWORD_MODE_1, "寮€鍚儹璇嶅寮哄姛鑳?)
  ];

  var _result = "";
  var _btn_text = "寮€濮嬭瘑鍒?;
  void Function()? _btn_onclick;
  final _params = OneSentenceASRParams();
  final _controller = OneSentenceASRController();
  int _datasource = 0;
  var _recorder = FlutterSoundRecorder();
  var _stream_ctl = StreamController<Uint8List>();

  @override
  void initState() {
    super.initState();
    _btn_onclick = _onclick;
  }

  @override
  dispose() async {
    super.dispose();
    await _stop_record();
  }

  Future<void> _onclick() async {
    if (_datasource == 2) {
      start_record();
    } else {
      if (_datasource == 0) {
        _params.binary_data =
            Uint8List.view((await rootBundle.load("assets/30s.wav")).buffer);
      }
      if (_datasource == 1) {
        _params.url =
            "https://sdk-1300466766.cos.ap-shanghai.myqcloud.com/audios/test1.mp3";
      }
      setState(() {
        _btn_onclick = null;
        _btn_text = "璇嗗埆涓?;
        _result = "";
      });
      () async {
        await _start_recognize();
        setState(() {
          _btn_onclick = _onclick;
          _btn_text = "寮€濮嬭瘑鍒?;
        });
      }();
    }
  }

  Future<void> _start_recognize() async {
    try {
      _params.secretKey = 'REDACTED_TENCENT_SECRET_KEY';
      _params.secretID = 'REDACTED_TENCENT_SECRET_ID';
      _params.token = '';
      _result = (await _controller.recognize(_params)).response_body;
    } catch (e) {
      _result = e.toString();
    }
    setState(() {});
  }

  Future<void> _stop_record() async {
    await _recorder.stopRecorder();
    await _recorder.closeRecorder();
    _stream_ctl.close();
  }

  Future<void> start_record() async {
    setState(() {
      _btn_onclick = null;
      _btn_text = "鍋滄褰曢煶";
    });
    try {
      _stream_ctl = StreamController<Uint8List>();
      var status = await Permission.microphone.status;
      if (await Permission.microphone.isDenied) {
        status = await Permission.microphone.request();
      }
      if (status.isDenied || status.isPermanentlyDenied) {
        await openAppSettings();
        setState(() {
          _result = "鏈幏鍙栧綍闊虫潈闄?璇峰墠寰€璁剧疆寮€鍚?;
          _btn_text = "寮€濮嬪綍闊?;
          _btn_onclick = _onclick;
        });
        return;
      }
      await _recorder.openRecorder();
      await _recorder.startRecorder(
          codec: Codec.pcm16,
          sampleRate: 16000,
          numChannels: 1,
          toStream: _stream_ctl.sink);
      _read_data();
    } catch (e) {
      setState(() {
        _result = e.toString();
        _btn_text = "寮€濮嬪綍闊?;
        _btn_onclick = _onclick;
      });
    }
  }

  Future<void> _read_data() async {
    setState(() {
      _btn_onclick = _stop_record;
      _btn_text = "鍋滄褰曢煶";
      _result = "";
    });
    var builder = BytesBuilder();
    await for (var data in _stream_ctl.stream) {
      builder.add(data);
        }
    _params.binary_data = builder.toBytes();
    _params.voice_format = OneSentenceASRParams.FORMAT_PCM;
    await _start_recognize();
    setState(() {
      _btn_onclick = _onclick;
      _btn_text = "寮€濮嬭瘑鍒?;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
        home: Scaffold(
      appBar: AppBar(
        title: const Text('涓€鍙ヨ瘽璇嗗埆绀轰緥'),
        leading: BackButton(onPressed: () {
          Navigator.pop(context);
        }),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(5, 0, 5, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ExpansionTile(
            title: const Text("璁剧疆"),
            children: [
              Column(
                children: [
                  Row(
                    children: [
                      const Expanded(child: Text('鏁版嵁婧?)),
                      DropdownButton<int>(
                          items: const [
                            DropdownMenuItem(
                              value: 0,
                              child: Text("鏈湴鏂囦欢"),
                            ),
                            DropdownMenuItem(
                              value: 1,
                              child: Text("URL"),
                            ),
                            DropdownMenuItem(value: 2, child: Text("褰曢煶")),
                          ],
                          value: _datasource,
                          onChanged: (e) {
                            setState(() {
                              if (e == 0) {
                                _params.voice_format =
                                    OneSentenceASRParams.FORMAT_WAV;
                              } else if (e == 1) {
                                _params.voice_format =
                                    OneSentenceASRParams.FORMAT_MP3;
                              }
                              _datasource = e!;
                            });
                          })
                    ],
                  ),
                  Row(
                    children: [
                      const Expanded(child: Text('寮曟搸绫诲瀷')),
                      DropdownButton(
                        value: _params.eng_serice_type,
                        items: _eng_service_type
                            .map<DropdownMenuItem>((e) => DropdownMenuItem(
                                value: e.val, child: Text(e.label)))
                            .toList(),
                        onChanged: (e) => setState(() {
                          _params.eng_serice_type = e;
                        }),
                      )
                    ],
                  ),
                  Row(
                    children: [
                      const Expanded(child: Text('闊抽鏍煎紡')),
                      DropdownButton(
                        value: _params.voice_format,
                        items: _voice_format
                            .map<DropdownMenuItem>((e) => DropdownMenuItem(
                                value: e.val, child: Text(e.label)))
                            .toList(),
                        onChanged: (e) => setState(() {
                          _params.voice_format = e;
                        }),
                      )
                    ],
                  ),
                  Row(
                    children: [
                      const Expanded(child: Text('璇嶇骇鏃堕棿鎴?)),
                      DropdownButton(
                          value: (() {
                            if (_params.word_info != null) {
                              return _params.word_info;
                            } else {
                              return -1;
                            }
                          })(),
                          items: _word_info
                              .map((e) => DropdownMenuItem<int>(
                                  value: e.val, child: Text(e.label)))
                              .toList(),
                          onChanged: (e) {
                            setState(() {
                              if (e == -1) {
                                _params.word_info = null;
                              } else {
                                _params.word_info = e;
                              }
                            });
                          })
                    ],
                  ),
                  Row(
                    children: [
                      const Expanded(child: Text('鑴忚瘝杩囨护')),
                      DropdownButton(
                          value: (() {
                            if (_params.filter_dirty != null) {
                              return _params.filter_dirty;
                            } else {
                              return -1;
                            }
                          })(),
                          items: _filter_dirty
                              .map((e) => DropdownMenuItem<int>(
                                  value: e.val, child: Text(e.label)))
                              .toList(),
                          onChanged: (e) {
                            setState(() {
                              if (e == -1) {
                                _params.filter_dirty = null;
                              } else {
                                _params.filter_dirty = e;
                              }
                            });
                          })
                    ],
                  ),
                  Row(
                    children: [
                      const Expanded(child: Text('璇皵璇嶈繃婊?)),
                      DropdownButton(
                          value: (() {
                            if (_params.filter_modal != null) {
                              return _params.filter_modal;
                            } else {
                              return -1;
                            }
                          })(),
                          items: _filter_modal
                              .map((e) => DropdownMenuItem<int>(
                                  value: e.val, child: Text(e.label)))
                              .toList(),
                          onChanged: (e) {
                            setState(() {
                              if (e == -1) {
                                _params.filter_modal = null;
                              } else {
                                _params.filter_modal = e;
                              }
                            });
                          })
                    ],
                  ),
                  Row(
                    children: [
                      const Expanded(child: Text('鏍囩偣绗﹀彿杩囨护')),
                      DropdownButton(
                          value: (() {
                            if (_params.filter_punc != null) {
                              return _params.filter_punc;
                            } else {
                              return -1;
                            }
                          })(),
                          items: _filter_punc
                              .map((e) => DropdownMenuItem<int>(
                                  value: e.val, child: Text(e.label)))
                              .toList(),
                          onChanged: (e) {
                            setState(() {
                              if (e == -1) {
                                _params.filter_punc = null;
                              } else {
                                _params.filter_punc = e;
                              }
                            });
                          })
                    ],
                  ),
                  Row(
                    children: [
                      const Expanded(child: Text('鏁板瓧杞崲')),
                      DropdownButton(
                          value: (() {
                            if (_params.convert_num_mode != null) {
                              return _params.convert_num_mode;
                            } else {
                              return -1;
                            }
                          })(),
                          items: _convert_num_mode
                              .map((e) => DropdownMenuItem<int>(
                                  value: e.val, child: Text(e.label)))
                              .toList(),
                          onChanged: (e) {
                            setState(() {
                              if (e == -1) {
                                _params.convert_num_mode = null;
                              } else {
                                _params.convert_num_mode = e;
                              }
                            });
                          })
                    ],
                  ),
                  Row(
                    children: [
                      const Expanded(child: Text('鐑瘝澧炲己')),
                      DropdownButton(
                          value: (() {
                            if (_params.reinforce_hotword != null) {
                              return _params.reinforce_hotword;
                            } else {
                              return -1;
                            }
                          })(),
                          items: _reinforce_hotword
                              .map((e) => DropdownMenuItem<int>(
                                  value: e.val, child: Text(e.label)))
                              .toList(),
                          onChanged: (e) {
                            setState(() {
                              if (e == -1) {
                                _params.reinforce_hotword = null;
                              } else {
                                _params.reinforce_hotword = e;
                              }
                            });
                          })
                    ],
                  ),
                ],
              )
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            children: [
              ElevatedButton(onPressed: _btn_onclick, child: Text(_btn_text)),
            ],
          ),
          const SizedBox(height: 10),
          const ListTile(title: Text('璇嗗埆缁撴灉')),
          const SizedBox(height: 5),
          Text(_result)
        ]),
      ),
    ));
  }
}

