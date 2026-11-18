-module(telega@internal@method_info).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([lookup_idempotent/1, is_idempotent/1, methods/0, is_method/1]).
-moduledoc(false).

-spec lookup_idempotent(binary()) -> {ok, boolean()} | {error, nil}.
-doc(false).
lookup_idempotent(Method) ->
    case Method of
        ~"addStickerToSet" ->
            {ok, false};

        ~"answerCallbackQuery" ->
            {ok, true};

        ~"answerChatJoinRequestQuery" ->
            {ok, true};

        ~"answerGuestQuery" ->
            {ok, false};

        ~"answerInlineQuery" ->
            {ok, true};

        ~"answerPreCheckoutQuery" ->
            {ok, true};

        ~"answerShippingQuery" ->
            {ok, true};

        ~"answerWebAppQuery" ->
            {ok, false};

        ~"approveChatJoinRequest" ->
            {ok, true};

        ~"approveSuggestedPost" ->
            {ok, true};

        ~"banChatMember" ->
            {ok, true};

        ~"banChatSenderChat" ->
            {ok, true};

        ~"close" ->
            {ok, true};

        ~"closeForumTopic" ->
            {ok, true};

        ~"closeGeneralForumTopic" ->
            {ok, true};

        ~"convertGiftToStars" ->
            {ok, false};

        ~"copyMessage" ->
            {ok, false};

        ~"copyMessages" ->
            {ok, false};

        ~"createChatInviteLink" ->
            {ok, false};

        ~"createChatSubscriptionInviteLink" ->
            {ok, false};

        ~"createForumTopic" ->
            {ok, false};

        ~"createInvoiceLink" ->
            {ok, false};

        ~"createNewStickerSet" ->
            {ok, false};

        ~"declineChatJoinRequest" ->
            {ok, true};

        ~"declineSuggestedPost" ->
            {ok, true};

        ~"deleteAllMessageReactions" ->
            {ok, true};

        ~"deleteBusinessMessages" ->
            {ok, true};

        ~"deleteChatPhoto" ->
            {ok, true};

        ~"deleteChatStickerSet" ->
            {ok, true};

        ~"deleteEphemeralMessage" ->
            {ok, true};

        ~"deleteForumTopic" ->
            {ok, true};

        ~"deleteMessage" ->
            {ok, true};

        ~"deleteMessageReaction" ->
            {ok, true};

        ~"deleteMessages" ->
            {ok, true};

        ~"deleteMyCommands" ->
            {ok, true};

        ~"deleteStickerFromSet" ->
            {ok, true};

        ~"deleteStickerSet" ->
            {ok, true};

        ~"deleteStory" ->
            {ok, true};

        ~"deleteWebhook" ->
            {ok, true};

        ~"editChatInviteLink" ->
            {ok, true};

        ~"editChatSubscriptionInviteLink" ->
            {ok, true};

        ~"editEphemeralMessageCaption" ->
            {ok, true};

        ~"editEphemeralMessageMedia" ->
            {ok, true};

        ~"editEphemeralMessageReplyMarkup" ->
            {ok, true};

        ~"editEphemeralMessageText" ->
            {ok, true};

        ~"editForumTopic" ->
            {ok, true};

        ~"editGeneralForumTopic" ->
            {ok, true};

        ~"editMessageCaption" ->
            {ok, true};

        ~"editMessageChecklist" ->
            {ok, true};

        ~"editMessageLiveLocation" ->
            {ok, true};

        ~"editMessageMedia" ->
            {ok, true};

        ~"editMessageReplyMarkup" ->
            {ok, true};

        ~"editMessageText" ->
            {ok, true};

        ~"editStory" ->
            {ok, true};

        ~"editUserStarSubscription" ->
            {ok, true};

        ~"exportChatInviteLink" ->
            {ok, false};

        ~"forwardMessage" ->
            {ok, false};

        ~"forwardMessages" ->
            {ok, false};

        ~"getAvailableGifts" ->
            {ok, true};

        ~"getBusinessAccountGifts" ->
            {ok, true};

        ~"getBusinessAccountStarBalance" ->
            {ok, true};

        ~"getBusinessConnection" ->
            {ok, true};

        ~"getChat" ->
            {ok, true};

        ~"getChatAdministrators" ->
            {ok, true};

        ~"getChatGifts" ->
            {ok, true};

        ~"getChatMember" ->
            {ok, true};

        ~"getChatMemberCount" ->
            {ok, true};

        ~"getChatMenuButton" ->
            {ok, true};

        ~"getCustomEmojiStickers" ->
            {ok, true};

        ~"getFile" ->
            {ok, true};

        ~"getForumTopicIconStickers" ->
            {ok, true};

        ~"getGameHighScores" ->
            {ok, true};

        ~"getManagedBotAccessSettings" ->
            {ok, true};

        ~"getManagedBotToken" ->
            {ok, true};

        ~"getMe" ->
            {ok, true};

        ~"getMyCommands" ->
            {ok, true};

        ~"getMyDefaultAdministratorRights" ->
            {ok, true};

        ~"getMyDescription" ->
            {ok, true};

        ~"getMyName" ->
            {ok, true};

        ~"getMyShortDescription" ->
            {ok, true};

        ~"getMyStarBalance" ->
            {ok, true};

        ~"getStarTransactions" ->
            {ok, true};

        ~"getStickerSet" ->
            {ok, true};

        ~"getUpdates" ->
            {ok, true};

        ~"getUserChatBoosts" ->
            {ok, true};

        ~"getUserGifts" ->
            {ok, true};

        ~"getUserPersonalChatMessages" ->
            {ok, true};

        ~"getUserProfileAudios" ->
            {ok, true};

        ~"getUserProfilePhotos" ->
            {ok, true};

        ~"getWebhookInfo" ->
            {ok, true};

        ~"giftPremiumSubscription" ->
            {ok, false};

        ~"hideGeneralForumTopic" ->
            {ok, true};

        ~"leaveChat" ->
            {ok, true};

        ~"logOut" ->
            {ok, true};

        ~"pinChatMessage" ->
            {ok, true};

        ~"postStory" ->
            {ok, false};

        ~"promoteChatMember" ->
            {ok, true};

        ~"readBusinessMessage" ->
            {ok, true};

        ~"refundStarPayment" ->
            {ok, false};

        ~"removeBusinessAccountProfilePhoto" ->
            {ok, true};

        ~"removeChatVerification" ->
            {ok, true};

        ~"removeMyProfilePhoto" ->
            {ok, true};

        ~"removeUserVerification" ->
            {ok, true};

        ~"reopenForumTopic" ->
            {ok, true};

        ~"reopenGeneralForumTopic" ->
            {ok, true};

        ~"replaceManagedBotToken" ->
            {ok, false};

        ~"replaceStickerInSet" ->
            {ok, false};

        ~"repostStory" ->
            {ok, false};

        ~"restrictChatMember" ->
            {ok, true};

        ~"revokeChatInviteLink" ->
            {ok, true};

        ~"savePreparedInlineMessage" ->
            {ok, false};

        ~"savePreparedKeyboardButton" ->
            {ok, false};

        ~"sendAnimation" ->
            {ok, false};

        ~"sendAudio" ->
            {ok, false};

        ~"sendChatAction" ->
            {ok, true};

        ~"sendChatJoinRequestWebApp" ->
            {ok, false};

        ~"sendChecklist" ->
            {ok, false};

        ~"sendContact" ->
            {ok, false};

        ~"sendDice" ->
            {ok, false};

        ~"sendDocument" ->
            {ok, false};

        ~"sendGame" ->
            {ok, false};

        ~"sendGift" ->
            {ok, false};

        ~"sendInvoice" ->
            {ok, false};

        ~"sendLivePhoto" ->
            {ok, false};

        ~"sendLocation" ->
            {ok, false};

        ~"sendMediaGroup" ->
            {ok, false};

        ~"sendMessage" ->
            {ok, false};

        ~"sendMessageDraft" ->
            {ok, false};

        ~"sendPaidMedia" ->
            {ok, false};

        ~"sendPhoto" ->
            {ok, false};

        ~"sendPoll" ->
            {ok, false};

        ~"sendRichMessage" ->
            {ok, false};

        ~"sendRichMessageDraft" ->
            {ok, false};

        ~"sendSticker" ->
            {ok, false};

        ~"sendVenue" ->
            {ok, false};

        ~"sendVideo" ->
            {ok, false};

        ~"sendVideoNote" ->
            {ok, false};

        ~"sendVoice" ->
            {ok, false};

        ~"setBusinessAccountBio" ->
            {ok, true};

        ~"setBusinessAccountGiftSettings" ->
            {ok, true};

        ~"setBusinessAccountName" ->
            {ok, true};

        ~"setBusinessAccountProfilePhoto" ->
            {ok, true};

        ~"setBusinessAccountUsername" ->
            {ok, true};

        ~"setChatAdministratorCustomTitle" ->
            {ok, true};

        ~"setChatDescription" ->
            {ok, true};

        ~"setChatMemberTag" ->
            {ok, true};

        ~"setChatMenuButton" ->
            {ok, true};

        ~"setChatPermissions" ->
            {ok, true};

        ~"setChatPhoto" ->
            {ok, true};

        ~"setChatStickerSet" ->
            {ok, true};

        ~"setChatTitle" ->
            {ok, true};

        ~"setCustomEmojiStickerSetThumbnail" ->
            {ok, true};

        ~"setGameScore" ->
            {ok, true};

        ~"setManagedBotAccessSettings" ->
            {ok, true};

        ~"setMessageReaction" ->
            {ok, true};

        ~"setMyCommands" ->
            {ok, true};

        ~"setMyDefaultAdministratorRights" ->
            {ok, true};

        ~"setMyDescription" ->
            {ok, true};

        ~"setMyName" ->
            {ok, true};

        ~"setMyProfilePhoto" ->
            {ok, true};

        ~"setMyShortDescription" ->
            {ok, true};

        ~"setPassportDataErrors" ->
            {ok, true};

        ~"setStickerEmojiList" ->
            {ok, true};

        ~"setStickerKeywords" ->
            {ok, true};

        ~"setStickerMaskPosition" ->
            {ok, true};

        ~"setStickerPositionInSet" ->
            {ok, true};

        ~"setStickerSetThumbnail" ->
            {ok, true};

        ~"setStickerSetTitle" ->
            {ok, true};

        ~"setUserEmojiStatus" ->
            {ok, true};

        ~"setWebhook" ->
            {ok, true};

        ~"stopMessageLiveLocation" ->
            {ok, true};

        ~"stopPoll" ->
            {ok, true};

        ~"transferBusinessAccountStars" ->
            {ok, false};

        ~"transferGift" ->
            {ok, false};

        ~"unbanChatMember" ->
            {ok, true};

        ~"unbanChatSenderChat" ->
            {ok, true};

        ~"unhideGeneralForumTopic" ->
            {ok, true};

        ~"unpinAllChatMessages" ->
            {ok, true};

        ~"unpinAllForumTopicMessages" ->
            {ok, true};

        ~"unpinAllGeneralForumTopicMessages" ->
            {ok, true};

        ~"unpinChatMessage" ->
            {ok, true};

        ~"upgradeGift" ->
            {ok, false};

        ~"uploadStickerFile" ->
            {ok, false};

        ~"verifyChat" ->
            {ok, true};

        ~"verifyUser" ->
            {ok, true};

        _ ->
            {error, nil}
    end.

-spec is_idempotent(binary()) -> boolean().
-doc(false).
is_idempotent(Method) ->
    _pipe = lookup_idempotent(Method),
    gleam@result:unwrap(_pipe, false).

-spec methods() -> list(binary()).
-doc(false).
methods() ->
    [~"addStickerToSet", ~"answerCallbackQuery", ~"answerChatJoinRequestQuery", ~"answerGuestQuery", ~"answerInlineQuery", ~"answerPreCheckoutQuery", ~"answerShippingQuery", ~"answerWebAppQuery", ~"approveChatJoinRequest", ~"approveSuggestedPost", ~"banChatMember", ~"banChatSenderChat", ~"close", ~"closeForumTopic", ~"closeGeneralForumTopic", ~"convertGiftToStars", ~"copyMessage", ~"copyMessages", ~"createChatInviteLink", ~"createChatSubscriptionInviteLink", ~"createForumTopic", ~"createInvoiceLink", ~"createNewStickerSet", ~"declineChatJoinRequest", ~"declineSuggestedPost", ~"deleteAllMessageReactions", ~"deleteBusinessMessages", ~"deleteChatPhoto", ~"deleteChatStickerSet", ~"deleteEphemeralMessage", ~"deleteForumTopic", ~"deleteMessage", ~"deleteMessageReaction", ~"deleteMessages", ~"deleteMyCommands", ~"deleteStickerFromSet", ~"deleteStickerSet", ~"deleteStory", ~"deleteWebhook", ~"editChatInviteLink", ~"editChatSubscriptionInviteLink", ~"editEphemeralMessageCaption", ~"editEphemeralMessageMedia", ~"editEphemeralMessageReplyMarkup", ~"editEphemeralMessageText", ~"editForumTopic", ~"editGeneralForumTopic", ~"editMessageCaption", ~"editMessageChecklist", ~"editMessageLiveLocation", ~"editMessageMedia", ~"editMessageReplyMarkup", ~"editMessageText", ~"editStory", ~"editUserStarSubscription", ~"exportChatInviteLink", ~"forwardMessage", ~"forwardMessages", ~"getAvailableGifts", ~"getBusinessAccountGifts", ~"getBusinessAccountStarBalance", ~"getBusinessConnection", ~"getChat", ~"getChatAdministrators", ~"getChatGifts", ~"getChatMember", ~"getChatMemberCount", ~"getChatMenuButton", ~"getCustomEmojiStickers", ~"getFile", ~"getForumTopicIconStickers", ~"getGameHighScores", ~"getManagedBotAccessSettings", ~"getManagedBotToken", ~"getMe", ~"getMyCommands", ~"getMyDefaultAdministratorRights", ~"getMyDescription", ~"getMyName", ~"getMyShortDescription", ~"getMyStarBalance", ~"getStarTransactions", ~"getStickerSet", ~"getUpdates", ~"getUserChatBoosts", ~"getUserGifts", ~"getUserPersonalChatMessages", ~"getUserProfileAudios", ~"getUserProfilePhotos", ~"getWebhookInfo", ~"giftPremiumSubscription", ~"hideGeneralForumTopic", ~"leaveChat", ~"logOut", ~"pinChatMessage", ~"postStory", ~"promoteChatMember", ~"readBusinessMessage", ~"refundStarPayment", ~"removeBusinessAccountProfilePhoto", ~"removeChatVerification", ~"removeMyProfilePhoto", ~"removeUserVerification", ~"reopenForumTopic", ~"reopenGeneralForumTopic", ~"replaceManagedBotToken", ~"replaceStickerInSet", ~"repostStory", ~"restrictChatMember", ~"revokeChatInviteLink", ~"savePreparedInlineMessage", ~"savePreparedKeyboardButton", ~"sendAnimation", ~"sendAudio", ~"sendChatAction", ~"sendChatJoinRequestWebApp", ~"sendChecklist", ~"sendContact", ~"sendDice", ~"sendDocument", ~"sendGame", ~"sendGift", ~"sendInvoice", ~"sendLivePhoto", ~"sendLocation", ~"sendMediaGroup", ~"sendMessage", ~"sendMessageDraft", ~"sendPaidMedia", ~"sendPhoto", ~"sendPoll", ~"sendRichMessage", ~"sendRichMessageDraft", ~"sendSticker", ~"sendVenue", ~"sendVideo", ~"sendVideoNote", ~"sendVoice", ~"setBusinessAccountBio", ~"setBusinessAccountGiftSettings", ~"setBusinessAccountName", ~"setBusinessAccountProfilePhoto", ~"setBusinessAccountUsername", ~"setChatAdministratorCustomTitle", ~"setChatDescription", ~"setChatMemberTag", ~"setChatMenuButton", ~"setChatPermissions", ~"setChatPhoto", ~"setChatStickerSet", ~"setChatTitle", ~"setCustomEmojiStickerSetThumbnail", ~"setGameScore", ~"setManagedBotAccessSettings", ~"setMessageReaction", ~"setMyCommands", ~"setMyDefaultAdministratorRights", ~"setMyDescription", ~"setMyName", ~"setMyProfilePhoto", ~"setMyShortDescription", ~"setPassportDataErrors", ~"setStickerEmojiList", ~"setStickerKeywords", ~"setStickerMaskPosition", ~"setStickerPositionInSet", ~"setStickerSetThumbnail", ~"setStickerSetTitle", ~"setUserEmojiStatus", ~"setWebhook", ~"stopMessageLiveLocation", ~"stopPoll", ~"transferBusinessAccountStars", ~"transferGift", ~"unbanChatMember", ~"unbanChatSenderChat", ~"unhideGeneralForumTopic", ~"unpinAllChatMessages", ~"unpinAllForumTopicMessages", ~"unpinAllGeneralForumTopicMessages", ~"unpinChatMessage", ~"upgradeGift", ~"uploadStickerFile", ~"verifyChat", ~"verifyUser"].

-spec is_method(binary()) -> boolean().
-doc(false).
is_method(Method) ->
    _pipe = lookup_idempotent(Method),
    gleam@result:is_ok(_pipe).

