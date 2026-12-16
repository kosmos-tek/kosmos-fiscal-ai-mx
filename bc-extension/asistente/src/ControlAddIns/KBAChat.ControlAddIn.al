controladdin "KBA Chat"
{
    // v5.41: chat window of the BUSINESS ASSISTANT (page KBA Business Assistant). Bubbles for the user and the assistant, numbered steps,
    // links that open pages of the module (the click comes back to AL: LinkClicked) and suggestion chips. No internet is needed.
    // v5.42: logo in the header (img/kba_logo.png: replace it with the logo of the host app) (bundled image, as in Terms and Conditions) and suggestions by group.
    RequestedHeight = 640;
    MinimumHeight = 360;
    RequestedWidth = 760;
    MinimumWidth = 300;
    HorizontalStretch = true;
    HorizontalShrink = true;
    VerticalStretch = true;
    VerticalShrink = true;
    StartupScript = 'src/ControlAddIns/js/chat.js';
    Images = 'src/ControlAddIns/img/kba_logo.png';

    // v5.43: Kosmo floats beside the messages (gestures, short phrases, voice only after the user asks), FactBox mode (SetCompact) and
    // a support request box under the chat that goes back to AL with SupportRequested.
    event ControlReady();
    event Ask(Question: Text);
    event LinkClicked(LinkId: Integer);
    event SupportRequested(Description: Text);
    procedure AddMessage(Role: Text; Html: Text);
    procedure SetSuggestions(SuggestionsJson: Text);
    procedure SetBusy(Busy: Boolean);
    procedure SetTitle(Title: Text; Subtitle: Text);
    procedure SetCompact(Compact: Boolean);
    procedure SetContext(Screen: Text; ContextText: Text);
    procedure SetVoice(Allowed: Boolean);
    procedure SupportResult(Ok: Boolean; Message: Text);
}
