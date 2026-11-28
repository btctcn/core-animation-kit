import Foundation

struct ChatMessage {
    let text: String
    let outgoing: Bool
}

/// Consecutive messages from one side; each group is its own collection view
/// section, which gives the inset-group spacing of a chat.
struct MessageGroup {
    let messages: [ChatMessage]
}

enum ChatFixture {

    static let groups: [MessageGroup] = [
        MessageGroup(messages: [
            ChatMessage(text: "Привет! Ты видел пост про порталы в Core Animation?", outgoing: false),
            ChatMessage(text: "Там градиент у баблов не рисуется, а реплицируется слоями", outgoing: false),
        ]),
        MessageGroup(messages: [
            ChatMessage(text: "Да, читал. Скрытый source + matchesPosition", outgoing: true),
        ]),
        MessageGroup(messages: [
            ChatMessage(text: "И бабл просто «проезжает» по фону при скролле", outgoing: false),
            ChatMessage(text: "Без пересчёта contentOffset и без ручного рисования", outgoing: false),
            ChatMessage(text: "Красиво же", outgoing: false),
        ]),
        MessageGroup(messages: [
            ChatMessage(text: "Очень. Это тот самый «отверстие в стене»", outgoing: true),
            ChatMessage(text: "Проверил: в safe-режиме снапшот в бабле уже не едет", outgoing: true),
        ]),
        MessageGroup(messages: [
            ChatMessage(text: "Покажи демо, когда соберёшь", outgoing: false),
        ]),
        MessageGroup(messages: [
            ChatMessage(text: "Уже собираю. Скину скриншоты до и после скролла", outgoing: true),
        ]),
        MessageGroup(messages: [
            ChatMessage(text: "Кстати, группы баблов тоже должны быть вставками, а не сплошной лентой", outgoing: false),
            ChatMessage(text: "По несколько подряд от одного отправителя", outgoing: false),
        ]),
        MessageGroup(messages: [
            ChatMessage(text: "Так и сделано — каждая группа это секция", outgoing: true),
            ChatMessage(text: "С короткими хвостиками у последнего сообщения", outgoing: true),
            ChatMessage(text: "И градиент у входящих и исходящих разный", outgoing: true),
        ]),
        MessageGroup(messages: [
            ChatMessage(text: "Отлично. Тогда это прямо Telegram-эффект", outgoing: false),
            ChatMessage(text: "Ещё бы скролл вверх и вниз проверить", outgoing: false),
        ]),
        MessageGroup(messages: [
            ChatMessage(text: "Скролл в обе стороны работает, градиент не пересчитывается вручную", outgoing: true),
        ]),
        MessageGroup(messages: [
            ChatMessage(text: "Жду ссылку на репозиторий", outgoing: false),
        ]),
    ]
}
