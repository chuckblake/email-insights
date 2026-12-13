# Be sure to restart your server when you modify this file.

# Configure parameters to be partially matched (e.g. passw matches password) and filtered from the log file.
Rails.application.config.filter_parameters += [
  :passw, :email, :secret, :token, :_key, :crypt, :salt, :certificate, :otp, :ssn,
  :cvv, :card_number, :authorization
]

# Postmark sends raw mail as top-level JSON. Keep its payload out of request logs.
# Journey labels, brands and whole draft editions are filtered before validation,
# so rejected input that holds a tracking alias is never logged either.
Rails.application.config.filter_parameters += [
  /\A(?:From.*|To.*|Cc.*|Bcc.*|OriginalRecipient|ReplyTo|Subject|MessageID|MailboxHash|Headers|Attachments|HtmlBody|TextBody|StrippedTextReply|RawEmail|body|subject|label|brand|edition)\z/i
]

# Survey free text may include personal or customer details.
Rails.application.config.filter_parameters << :beta_signup
