#!C:\Perl64\bin\perl.exe
$| = 1;
#use warnings;
use strict;
use threads;
use threads::shared;
use Thread::Queue;
use DBI;
use Getopt::Long;
use FindBin;
use Config;
use File::Basename;
use Term::ReadKey;
use Cwd qw(cwd);
use Try::Tiny;
use Data::Dumper qw(Dumper);
use HTTP::Date;
use File::Copy;

{package MIME::Lite;
use strict;
require 5.004;    ### for /c modifier in m/\G.../gc modifier

=head1 NAME

MIME::Lite - low-calorie MIME generator

=head1 WAIT!

MIME::Lite is not recommended by its current maintainer.  There are a number of
alternatives, like Email::MIME or MIME::Entity and Email::Sender, which you
should probably use instead.  MIME::Lite continues to accrue weird bug reports,
and it is not receiving a large amount of refactoring due to the availability
of better alternatives.  Please consider using something else.

=head1 SYNOPSIS

Create and send using the default send method for your OS a single-part message:

    use MIME::Lite;
    ### Create a new single-part message, to send a GIF file:
    $msg = MIME::Lite->new(
        From     => 'me@myhost.com',
        To       => 'you@yourhost.com',
        Cc       => 'some@other.com, some@more.com',
        Subject  => 'Helloooooo, nurse!',
        Type     => 'image/gif',
        Encoding => 'base64',
        Path     => 'hellonurse.gif'
    );
    $msg->send; # send via default

Create a multipart message (i.e., one with attachments) and send it SMTP

    ### Create a new multipart message:
    $msg = MIME::Lite->new(
        From    => 'me@myhost.com',
        To      => 'you@yourhost.com',
        Cc      => 'some@other.com, some@more.com',
        Subject => 'A message with 2 parts...',
        Type    => 'multipart/mixed'
    );

    ### Add parts (each "attach" has same arguments as "new"):
    $msg->attach(
        Type     => 'TEXT',
        Data     => "Here's the GIF file you wanted"
    );
    $msg->attach(
        Type     => 'image/gif',
        Path     => 'aaa000123.gif',
        Filename => 'logo.gif',
        Disposition => 'attachment'
    );
    ### use Net:SMTP to do the sending
    $msg->send('smtp','some.host', Debug=>1 );

Output a message:

    ### Format as a string:
    $str = $msg->as_string;

    ### Print to a filehandle (say, a "sendmail" stream):
    $msg->print(\*SENDMAIL);

Send a message:

    ### Send in the "best" way (the default is to use "sendmail"):
    $msg->send;
    ### Send a specific way:
    $msg->send('type',@args);

Specify default send method:

    MIME::Lite->send('smtp','some.host',Debug=>0);

with authentication

    MIME::Lite->send('smtp','some.host', AuthUser=>$user, AuthPass=>$pass);

=head1 DESCRIPTION

In the never-ending quest for great taste with fewer calories,
we proudly present: I<MIME::Lite>.

MIME::Lite is intended as a simple, standalone module for generating
(not parsing!) MIME messages... specifically, it allows you to
output a simple, decent single- or multi-part message with text or binary
attachments.  It does not require that you have the Mail:: or MIME::
modules installed, but will work with them if they are.

You can specify each message part as either the literal data itself (in
a scalar or array), or as a string which can be given to open() to get
a readable filehandle (e.g., "<filename" or "somecommand|").

You don't need to worry about encoding your message data:
this module will do that for you.  It handles the 5 standard MIME encodings.

=head1 EXAMPLES

=head2 Create a simple message containing just text

    $msg = MIME::Lite->new(
        From     =>'me@myhost.com',
        To       =>'you@yourhost.com',
        Cc       =>'some@other.com, some@more.com',
        Subject  =>'Helloooooo, nurse!',
        Data     =>"How's it goin', eh?"
    );

=head2 Create a simple message containing just an image

    $msg = MIME::Lite->new(
        From     =>'me@myhost.com',
        To       =>'you@yourhost.com',
        Cc       =>'some@other.com, some@more.com',
        Subject  =>'Helloooooo, nurse!',
        Type     =>'image/gif',
        Encoding =>'base64',
        Path     =>'hellonurse.gif'
    );


=head2 Create a multipart message

    ### Create the multipart "container":
    $msg = MIME::Lite->new(
        From    =>'me@myhost.com',
        To      =>'you@yourhost.com',
        Cc      =>'some@other.com, some@more.com',
        Subject =>'A message with 2 parts...',
        Type    =>'multipart/mixed'
    );

    ### Add the text message part:
    ### (Note that "attach" has same arguments as "new"):
    $msg->attach(
        Type     =>'TEXT',
        Data     =>"Here's the GIF file you wanted"
    );

    ### Add the image part:
    $msg->attach(
        Type        =>'image/gif',
        Path        =>'aaa000123.gif',
        Filename    =>'logo.gif',
        Disposition => 'attachment'
    );


=head2 Attach a GIF to a text message

This will create a multipart message exactly as above, but using the
"attach to singlepart" hack:

    ### Start with a simple text message:
    $msg = MIME::Lite->new(
        From    =>'me@myhost.com',
        To      =>'you@yourhost.com',
        Cc      =>'some@other.com, some@more.com',
        Subject =>'A message with 2 parts...',
        Type    =>'TEXT',
        Data    =>"Here's the GIF file you wanted"
    );

    ### Attach a part... the make the message a multipart automatically:
    $msg->attach(
        Type     =>'image/gif',
        Path     =>'aaa000123.gif',
        Filename =>'logo.gif'
    );


=head2 Attach a pre-prepared part to a message

    ### Create a standalone part:
    $part = MIME::Lite->new(
        Top      => 0,
        Type     =>'text/html',
        Data     =>'<H1>Hello</H1>',
    );
    $part->attr('content-type.charset' => 'UTF-8');
    $part->add('X-Comment' => 'A message for you');

    ### Attach it to any message:
    $msg->attach($part);


=head2 Print a message to a filehandle

    ### Write it to a filehandle:
    $msg->print(\*STDOUT);

    ### Write just the header:
    $msg->print_header(\*STDOUT);

    ### Write just the encoded body:
    $msg->print_body(\*STDOUT);


=head2 Print a message into a string

    ### Get entire message as a string:
    $str = $msg->as_string;

    ### Get just the header:
    $str = $msg->header_as_string;

    ### Get just the encoded body:
    $str = $msg->body_as_string;


=head2 Send a message

    ### Send in the "best" way (the default is to use "sendmail"):
    $msg->send;


=head2 Send an HTML document... with images included!

    $msg = MIME::Lite->new(
         To      =>'you@yourhost.com',
         Subject =>'HTML with in-line images!',
         Type    =>'multipart/related'
    );
    $msg->attach(
        Type => 'text/html',
        Data => qq{
            <body>
                Here's <i>my</i> image:
                <img src="cid:myimage.gif">
            </body>
        },
    );
    $msg->attach(
        Type => 'image/gif',
        Id   => 'myimage.gif',
        Path => '/path/to/somefile.gif',
    );
    $msg->send();


=head2 Change how messages are sent

    ### Do something like this in your 'main':
    if ($I_DONT_HAVE_SENDMAIL) {
       MIME::Lite->send('smtp', $host, Timeout=>60,
           AuthUser=>$user, AuthPass=>$pass);
    }

    ### Now this will do the right thing:
    $msg->send;         ### will now use Net::SMTP as shown above

=head1 PUBLIC INTERFACE

=head2 Global configuration

To alter the way the entire module behaves, you have the following
methods/options:

=over 4


=item MIME::Lite->field_order()

When used as a L<classmethod|/field_order>, this changes the default
order in which headers are output for I<all> messages.
However, please consider using the instance method variant instead,
so you won't stomp on other message senders in the same application.


=item MIME::Lite->quiet()

This L<classmethod|/quiet> can be used to suppress/unsuppress
all warnings coming from this module.


=item MIME::Lite->send()

When used as a L<classmethod|/send>, this can be used to specify
a different default mechanism for sending message.
The initial default is:

    MIME::Lite->send("sendmail", "/usr/lib/sendmail -t -oi -oem");

However, you should consider the similar but smarter and taint-safe variant:

    MIME::Lite->send("sendmail");

Or, for non-Unix users:

    MIME::Lite->send("smtp");


=item $MIME::Lite::AUTO_CC

If true, automatically send to the Cc/Bcc addresses for send_by_smtp().
Default is B<true>.


=item $MIME::Lite::AUTO_CONTENT_TYPE

If true, try to automatically choose the content type from the file name
in C<new()>/C<build()>.  In other words, setting this true changes the
default C<Type> from C<"TEXT"> to C<"AUTO">.

Default is B<false>, since we must maintain backwards-compatibility
with prior behavior.  B<Please> consider keeping it false,
and just using Type 'AUTO' when you build() or attach().


=item $MIME::Lite::AUTO_ENCODE

If true, automatically choose the encoding from the content type.
Default is B<true>.


=item $MIME::Lite::AUTO_VERIFY

If true, check paths to attachments right before printing, raising an exception
if any path is unreadable.
Default is B<true>.


=item $MIME::Lite::PARANOID

If true, we won't attempt to use MIME::Base64, MIME::QuotedPrint,
or MIME::Types, even if they're available.
Default is B<false>.  Please consider keeping it false,
and trusting these other packages to do the right thing.


=back

=cut

use Carp ();
use FileHandle;

use vars qw(
  $AUTO_CC
  $AUTO_CONTENT_TYPE
  $AUTO_ENCODE
  $AUTO_VERIFY
  $PARANOID
  $QUIET
  $VANILLA
  $VERSION
  $DEBUG
);


# GLOBALS, EXTERNAL/CONFIGURATION...
$VERSION = '3.028';

### Automatically interpret CC/BCC for SMTP:
$AUTO_CC = 1;

### Automatically choose content type from file name:
$AUTO_CONTENT_TYPE = 0;

### Automatically choose encoding from content type:
$AUTO_ENCODE = 1;

### Check paths right before printing:
$AUTO_VERIFY = 1;

### Set this true if you don't want to use MIME::Base64/QuotedPrint/Types:
$PARANOID = 0;

### Don't warn me about dangerous activities:
$QUIET = undef;

### Unsupported (for tester use): don't qualify boundary with time/pid:
$VANILLA = 0;

$MIME::Lite::DEBUG = 0;

#==============================
#==============================
#
# GLOBALS, INTERNAL...

my $Sender = "";
my $SENDMAIL = "";

if ( $^O =~ /win32|cygwin/i ) {
    $Sender = "smtp";
} else {
    ### Find sendmail:
    $Sender   = "sendmail";
    $SENDMAIL = "/usr/lib/sendmail";
    ( -x $SENDMAIL ) or ( $SENDMAIL = "/usr/sbin/sendmail" );
    ( -x $SENDMAIL ) or ( $SENDMAIL = "sendmail" );
    unless (-x $SENDMAIL) {
        require File::Spec;
        for my $dir (File::Spec->path) {
            if ( -x "$dir/sendmail" ) {
                $SENDMAIL = "$dir/sendmail";
                last;
            }
        }
    }
    unless (-x $SENDMAIL) {
        undef $SENDMAIL;
    }
}

### Our sending facilities:
my %SenderArgs = (
  sendmail  => [$SENDMAIL ? "$SENDMAIL -t -oi -oem" : undef],
  smtp      => [],
  sub       => [],
);

### Boundary counter:
my $BCount = 0;

### Known Mail/MIME fields... these, plus some general forms like
### "x-*", are recognized by build():
my %KnownField = map { $_ => 1 }
  qw(
  bcc         cc          comments      date          encrypted
  from        keywords    message-id    mime-version  organization
  received    references  reply-to      return-path   sender
  subject     to

  approved
);

### What external packages do we use for encoding?
my @Uses;

### Header order:
my @FieldOrder;

### See if we have File::Basename
my $HaveFileBasename = 0;
if ( eval "require File::Basename" ) {    # not affected by $PARANOID, core Perl
    $HaveFileBasename = 1;
    push @Uses, "F$File::Basename::VERSION";
}

### See if we have/want MIME::Types
my $HaveMimeTypes = 0;
if ( !$PARANOID and eval "require MIME::Types; MIME::Types->VERSION(1.28);" ) {
    $HaveMimeTypes = 1;
    push @Uses, "T$MIME::Types::VERSION";
}

#==============================
#==============================
#
# PRIVATE UTILITY FUNCTIONS...

#------------------------------
#
# fold STRING
#
# Make STRING safe as a field value.  Remove leading/trailing whitespace,
# and make sure newlines are represented as newline+space

sub fold {
    my $str = shift;
    $str =~ s/^\s*|\s*$//g;    ### trim
    $str =~ s/\n/\n /g;
    $str;
}

#------------------------------
#
# gen_boundary
#
# Generate a new boundary to use.
# The unsupported $VANILLA is for test purposes only.

sub gen_boundary {
    return ( "_----------=_" . ( $VANILLA ? '' : int(time) . $$ ) . $BCount++ );
}

#------------------------------
#
# is_mime_field FIELDNAME
#
# Is this a field I manage?

sub is_mime_field {
    $_[0] =~ /^(mime\-|content\-)/i;
}

#------------------------------
#
# extract_full_addrs STRING
# extract_only_addrs STRING
#
# Split STRING into an array of email addresses: somewhat of a KLUDGE.
#
# Unless paranoid, we try to load the real code before supplying our own.
BEGIN {
    my $ATOM      = '[^ \000-\037()<>@,;:\134"\056\133\135]+';
    my $QSTR      = '".*?"';
    my $WORD      = '(?:' . $QSTR . '|' . $ATOM . ')';
    my $DOMAIN    = '(?:' . $ATOM . '(?:' . '\\.' . $ATOM . ')*' . ')';
    my $LOCALPART = '(?:' . $WORD . '(?:' . '\\.' . $WORD . ')*' . ')';
    my $ADDR      = '(?:' . $LOCALPART . '@' . $DOMAIN . ')';
    my $PHRASE    = '(?:' . $WORD . ')+';
    my $SEP       = "(?:^\\s*|\\s*,\\s*)"; ### before elems in a list

    sub my_extract_full_addrs {
        my $str = shift;
        return unless $str;
        my @addrs;
        $str =~ s/\s/ /g; ### collapse whitespace

        pos($str) = 0;
        while ( $str !~ m{\G\s*\Z}gco ) {
            ### print STDERR "TACKLING: ".substr($str, pos($str))."\n";
            if ( $str =~ m{\G$SEP($PHRASE)\s*<\s*($ADDR)\s*>}gco ) {
                push @addrs, "$1 <$2>";
            } elsif ( $str =~ m{\G$SEP($ADDR)}gco or $str =~ m{\G$SEP($ATOM)}gco ) {
                push @addrs, $1;
            } else {
                my $problem = substr( $str, pos($str) );
                die "can't extract address at <$problem> in <$str>\n";
            }
        }
        return wantarray ? @addrs : $addrs[0];
    }

    sub my_extract_only_addrs {
        my @ret = map { /<([^>]+)>/ ? $1 : $_ } my_extract_full_addrs(@_);
        return wantarray ? @ret : $ret[0];
    }
}
#------------------------------


if ( !$PARANOID and eval "require Mail::Address" ) {
    push @Uses, "A$Mail::Address::VERSION";
    eval q{
                sub extract_full_addrs {
                    my @ret=map { $_->format } Mail::Address->parse($_[0]);
                    return wantarray ? @ret : $ret[0]
                }
                sub extract_only_addrs {
                    my @ret=map { $_->address } Mail::Address->parse($_[0]);
                    return wantarray ? @ret : $ret[0]
                }
    };    ### q
} else {
    eval q{
        *extract_full_addrs=*my_extract_full_addrs;
        *extract_only_addrs=*my_extract_only_addrs;
    };    ### q
}    ### if

#==============================
#==============================
#
# PRIVATE ENCODING FUNCTIONS...

#------------------------------
#
# encode_base64 STRING
#
# Encode the given string using BASE64.
# Unless paranoid, we try to load the real code before supplying our own.

if ( !$PARANOID and eval "require MIME::Base64" ) {
    import MIME::Base64 qw(encode_base64);
    push @Uses, "B$MIME::Base64::VERSION";
} else {
    eval q{
        sub encode_base64 {
            my $res = "";
            my $eol = "\n";

            pos($_[0]) = 0;        ### thanks, Andreas!
            while ($_[0] =~ /(.{1,45})/gs) {
            $res .= substr(pack('u', $1), 1);
            chop($res);
            }
            $res =~ tr|` -_|AA-Za-z0-9+/|;

            ### Fix padding at the end:
            my $padding = (3 - length($_[0]) % 3) % 3;
            $res =~ s/.{$padding}$/'=' x $padding/e if $padding;

            ### Break encoded string into lines of no more than 76 characters each:
            $res =~ s/(.{1,76})/$1$eol/g if (length $eol);
            return $res;
        } ### sub
  }    ### q
}    ### if

#------------------------------
#
# encode_qp STRING
#
# Encode the given string, LINE BY LINE, using QUOTED-PRINTABLE.
# Stolen from MIME::QuotedPrint by Gisle Aas, with a slight bug fix: we
# break lines earlier.  Notice that this seems not to work unless
# encoding line by line.
#
# Unless paranoid, we try to load the real code before supplying our own.

if ( !$PARANOID and eval "require MIME::QuotedPrint" ) {
    import MIME::QuotedPrint qw(encode_qp);
    push @Uses, "Q$MIME::QuotedPrint::VERSION";
} else {
    eval q{
        sub encode_qp {
            my $res = shift;
            local($_);
            $res =~ s/([^ \t\n!-<>-~])/sprintf("=%02X", ord($1))/eg;  ### rule #2,#3
            $res =~ s/([ \t]+)$/
              join('', map { sprintf("=%02X", ord($_)) }
                       split('', $1)
              )/egm;                        ### rule #3 (encode whitespace at eol)

            ### rule #5 (lines shorter than 76 chars, but can't break =XX escapes:
            my $brokenlines = "";
            $brokenlines .= "$1=\n" while $res =~ s/^(.{70}([^=]{2})?)//; ### 70 was 74
            $brokenlines =~ s/=\n$// unless length $res;
            "$brokenlines$res";
        } ### sub
  }    ### q
}    ### if


#------------------------------
#
# encode_8bit STRING
#
# Encode the given string using 8BIT.
# This breaks long lines into shorter ones.

sub encode_8bit {
    my $str = shift;
    $str =~ s/^(.{990})/$1\n/mg;
    $str;
}

#------------------------------
#
# encode_7bit STRING
#
# Encode the given string using 7BIT.
# This NO LONGER protects people through encoding.

sub encode_7bit {
    my $str = shift;
    $str =~ s/[\x80-\xFF]//g;
    $str =~ s/^(.{990})/$1\n/mg;
    $str;
}

#==============================
#==============================

=head2 Construction

=over 4

=cut


#------------------------------

=item new [PARAMHASH]

I<Class method, constructor.>
Create a new message object.

If any arguments are given, they are passed into C<build()>; otherwise,
just the empty object is created.

=cut


sub new {
    my $class = shift;

    ### Create basic object:
    my $self = { Attrs    => {},    ### MIME attributes
                 SubAttrs => {},    ### MIME sub-attributes
                 Header   => [],    ### explicit message headers
                 Parts    => [],    ### array of parts
    };
    bless $self, $class;

    ### Build, if needed:
    return ( @_ ? $self->build(@_) : $self );
}


#------------------------------

=item attach PART

=item attach PARAMHASH...

I<Instance method.>
Add a new part to this message, and return the new part.

If you supply a single PART argument, it will be regarded
as a MIME::Lite object to be attached.  Otherwise, this
method assumes that you are giving in the pairs of a PARAMHASH
which will be sent into C<new()> to create the new part.

One of the possibly-quite-useful hacks thrown into this is the
"attach-to-singlepart" hack: if you attempt to attach a part (let's
call it "part 1") to a message that doesn't have a content-type
of "multipart" or "message", the following happens:

=over 4

=item *

A new part (call it "part 0") is made.

=item *

The MIME attributes and data (but I<not> the other headers)
are cut from the "self" message, and pasted into "part 0".

=item *

The "self" is turned into a "multipart/mixed" message.

=item *

The new "part 0" is added to the "self", and I<then> "part 1" is added.

=back

One of the nice side-effects is that you can create a text message
and then add zero or more attachments to it, much in the same way
that a user agent like Netscape allows you to do.

=cut


sub attach {
    my $self = shift;
    my $attrs = $self->{Attrs};
    my $sub_attrs = $self->{SubAttrs};

    ### Create new part, if necessary:
    my $part1 = ( ( @_ == 1 ) ? shift: ref($self)->new( Top => 0, @_ ) );

    ### Do the "attach-to-singlepart" hack:
    if ( $attrs->{'content-type'} !~ m{^(multipart|message)/}i ) {

        ### Create part zero:
        my $part0 = ref($self)->new;

        ### Cut MIME stuff from self, and paste into part zero:
        foreach (qw(SubAttrs Attrs Data Path FH)) {
            $part0->{$_} = $self->{$_};
            delete( $self->{$_} );
        }
        $part0->top_level(0);    ### clear top-level attributes

        ### Make self a top-level multipart:
        $attrs = $self->{Attrs} ||= {};       ### reset (sam: bug?  this doesn't reset anything since Attrs is already a hash-ref)
        $sub_attrs = $self->{SubAttrs} ||= {};    ### reset
        $attrs->{'content-type'}              = 'multipart/mixed';
        $sub_attrs->{'content-type'}{'boundary'}      = gen_boundary();
        $attrs->{'content-transfer-encoding'} = '7bit';
        $self->top_level(1);      ### activate top-level attributes

        ### Add part 0:
        push @{ $self->{Parts} }, $part0;
    }

    ### Add the new part:
    push @{ $self->{Parts} }, $part1;
    $part1;
}

#------------------------------

=item build [PARAMHASH]

I<Class/instance method, initializer.>
Create (or initialize) a MIME message object.
Normally, you'll use the following keys in PARAMHASH:

   * Data, FH, or Path      (either one of these, or none if multipart)
   * Type                   (e.g., "image/jpeg")
   * From, To, and Subject  (if this is the "top level" of a message)

The PARAMHASH can contain the following keys:

=over 4

=item (fieldname)

Any field you want placed in the message header, taken from the
standard list of header fields (you don't need to worry about case):

    Approved      Encrypted     Received      Sender
    Bcc           From          References    Subject
    Cc            Keywords      Reply-To      To
    Comments      Message-ID    Resent-*      X-*
    Content-*     MIME-Version  Return-Path
    Date                        Organization

To give experienced users some veto power, these fields will be set
I<after> the ones I set... so be careful: I<don't set any MIME fields>
(like C<Content-type>) unless you know what you're doing!

To specify a fieldname that's I<not> in the above list, even one that's
identical to an option below, just give it with a trailing C<":">,
like C<"My-field:">.  When in doubt, that I<always> signals a mail
field (and it sort of looks like one too).

=item Data

I<Alternative to "Path" or "FH".>
The actual message data.  This may be a scalar or a ref to an array of
strings; if the latter, the message consists of a simple concatenation
of all the strings in the array.

=item Datestamp

I<Optional.>
If given true (or omitted), we force the creation of a C<Date:> field
stamped with the current date/time if this is a top-level message.
You may want this if using L<send_by_smtp()|/send_by_smtp>.
If you don't want this to be done, either provide your own Date
or explicitly set this to false.

=item Disposition

I<Optional.>
The content disposition, C<"inline"> or C<"attachment">.
The default is C<"inline">.

=item Encoding

I<Optional.>
The content transfer encoding that should be used to encode your data:

   Use encoding:     | If your message contains:
   ------------------------------------------------------------
   7bit              | Only 7-bit text, all lines <1000 characters
   8bit              | 8-bit text, all lines <1000 characters
   quoted-printable  | 8-bit text or long lines (more reliable than "8bit")
   base64            | Largely non-textual data: a GIF, a tar file, etc.

The default is taken from the Type; generally it is "binary" (no
encoding) for text/*, message/*, and multipart/*, and "base64" for
everything else.  A value of C<"binary"> is generally I<not> suitable
for sending anything but ASCII text files with lines under 1000
characters, so consider using one of the other values instead.

In the case of "7bit"/"8bit", long lines are automatically chopped to
legal length; in the case of "7bit", all 8-bit characters are
automatically I<removed>.  This may not be what you want, so pick your
encoding well!  For more info, see L<"A MIME PRIMER">.

=item FH

I<Alternative to "Data" or "Path".>
Filehandle containing the data, opened for reading.
See "ReadNow" also.

=item Filename

I<Optional.>
The name of the attachment.  You can use this to supply a
recommended filename for the end-user who is saving the attachment
to disk.  You only need this if the filename at the end of the
"Path" is inadequate, or if you're using "Data" instead of "Path".
You should I<not> put path information in here (e.g., no "/"
or "\" or ":" characters should be used).

=item Id

I<Optional.>
Same as setting "content-id".

=item Length

I<Optional.>
Set the content length explicitly.  Normally, this header is automatically
computed, but only under certain circumstances (see L<"Benign limitations">).

=item Path

I<Alternative to "Data" or "FH".>
Path to a file containing the data... actually, it can be any open()able
expression.  If it looks like a path, the last element will automatically
be treated as the filename.
See "ReadNow" also.

=item ReadNow

I<Optional, for use with "Path".>
If true, will open the path and slurp the contents into core now.
This is useful if the Path points to a command and you don't want
to run the command over and over if outputting the message several
times.  B<Fatal exception> raised if the open fails.

=item Top

I<Optional.>
If defined, indicates whether or not this is a "top-level" MIME message.
The parts of a multipart message are I<not> top-level.
Default is true.

=item Type

I<Optional.>
The MIME content type, or one of these special values (case-sensitive):

     "TEXT"   means "text/plain"
     "BINARY" means "application/octet-stream"
     "AUTO"   means attempt to guess from the filename, falling back
              to 'application/octet-stream'.  This is good if you have
              MIME::Types on your system and you have no idea what
              file might be used for the attachment.

The default is C<"TEXT">, but it will be C<"AUTO"> if you set
$AUTO_CONTENT_TYPE to true (sorry, but you have to enable
it explicitly, since we don't want to break code which depends
on the old behavior).

=back

A picture being worth 1000 words (which
is of course 2000 bytes, so it's probably more of an "icon" than a "picture",
but I digress...), here are some examples:

    $msg = MIME::Lite->build(
        From     => 'yelling@inter.com',
        To       => 'stocking@fish.net',
        Subject  => "Hi there!",
        Type     => 'TEXT',
        Encoding => '7bit',
        Data     => "Just a quick note to say hi!"
    );

    $msg = MIME::Lite->build(
        From     => 'dorothy@emerald-city.oz',
        To       => 'gesundheit@edu.edu.edu',
        Subject  => "A gif for U"
        Type     => 'image/gif',
        Path     => "/home/httpd/logo.gif"
    );

    $msg = MIME::Lite->build(
        From     => 'laughing@all.of.us',
        To       => 'scarlett@fiddle.dee.de',
        Subject  => "A gzipp'ed tar file",
        Type     => 'x-gzip',
        Path     => "gzip < /usr/inc/somefile.tar |",
        ReadNow  => 1,
        Filename => "somefile.tgz"
    );

To show you what's really going on, that last example could also
have been written:

    $msg = new MIME::Lite;
    $msg->build(
        Type     => 'x-gzip',
        Path     => "gzip < /usr/inc/somefile.tar |",
        ReadNow  => 1,
        Filename => "somefile.tgz"
    );
    $msg->add(From    => "laughing@all.of.us");
    $msg->add(To      => "scarlett@fiddle.dee.de");
    $msg->add(Subject => "A gzipp'ed tar file");

=cut


sub build {
    my $self   = shift;
    my %params = @_;
    my @params = @_;
    my $key;

    ### Miko's note: reorganized to check for exactly one of Data, Path, or FH
    ( defined( $params{Data} ) + defined( $params{Path} ) + defined( $params{FH} ) <= 1 )
      or Carp::croak "supply exactly zero or one of (Data|Path|FH).\n";

    ### Create new instance, if necessary:
    ref($self) or $self = $self->new;


    ### CONTENT-TYPE....
    ###

    ### Get content-type or content-type-macro:
    my $type = ( $params{Type} || ( $AUTO_CONTENT_TYPE ? 'AUTO' : 'TEXT' ) );

    ### Interpret content-type-macros:
    if    ( $type eq 'TEXT' )   { $type = 'text/plain'; }
    elsif ( $type eq 'HTML' )   { $type = 'text/html'; }
    elsif ( $type eq 'BINARY' ) { $type = 'application/octet-stream' }
    elsif ( $type eq 'AUTO' )   { $type = $self->suggest_type( $params{Path} ); }

    ### We now have a content-type; set it:
    $type = lc($type);
    my $attrs  = $self->{Attrs};
    my $sub_attrs  = $self->{SubAttrs};
    $attrs->{'content-type'} = $type;

    ### Get some basic attributes from the content type:
    my $is_multipart = ( $type =~ m{^(multipart)/}i );

    ### Add in the multipart boundary:
    if ($is_multipart) {
        my $boundary = gen_boundary();
        $sub_attrs->{'content-type'}{'boundary'} = $boundary;
    }


    ### CONTENT-ID...
    ###
    if ( defined $params{Id} ) {
        my $id = $params{Id};
        $id = "<$id>" unless $id =~ /\A\s*<.*>\s*\z/;
        $attrs->{'content-id'} = $id;
    }


    ### DATA OR PATH...
    ###    Note that we must do this *after* we get the content type,
    ###    in case read_now() is invoked, since it needs the binmode().

    ### Get data, as...
    ### ...either literal data:
    if ( defined( $params{Data} ) ) {
        $self->data( $params{Data} );
    }
    ### ...or a path to data:
    elsif ( defined( $params{Path} ) ) {
        $self->path( $params{Path} );    ### also sets filename
        $self->read_now if $params{ReadNow};
    }
    ### ...or a filehandle to data:
    ### Miko's note: this part works much like the path routine just above,
    elsif ( defined( $params{FH} ) ) {
        $self->fh( $params{FH} );
        $self->read_now if $params{ReadNow};    ### implement later
    }


    ### FILENAME... (added by Ian Smith <ian@safeway.dircon.co.uk> on 8/4/97)
    ###    Need this to make sure the filename is added.  The Filename
    ###    attribute is ignored, otherwise.
    if ( defined( $params{Filename} ) ) {
        $self->filename( $params{Filename} );
    }


    ### CONTENT-TRANSFER-ENCODING...
    ###

    ### Get it:
    my $enc =
      ( $params{Encoding} || ( $AUTO_ENCODE and $self->suggest_encoding($type) ) || 'binary' );
    $attrs->{'content-transfer-encoding'} = lc($enc);

    ### Sanity check:
    if ( $type =~ m{^(multipart|message)/} ) {
        ( $enc =~ m{^(7bit|8bit|binary)\Z} )
          or Carp::croak( "illegal MIME: " . "can't have encoding $enc with type $type\n" );
    }

    ### CONTENT-DISPOSITION...
    ###    Default is inline for single, none for multis:
    ###
    my $disp = ( $params{Disposition} or ( $is_multipart ? undef: 'inline' ) );
    $attrs->{'content-disposition'} = $disp;

    ### CONTENT-LENGTH...
    ###
    my $length;
    if ( exists( $params{Length} ) ) {    ### given by caller:
        $attrs->{'content-length'} = $params{Length};
    } else {                              ### compute it ourselves
        $self->get_length;
    }

    ### Init the top-level fields:
    my $is_top = defined( $params{Top} ) ? $params{Top} : 1;
    $self->top_level($is_top);

    ### Datestamp if desired:
    my $ds_wanted = $params{Datestamp};
    my $ds_defaulted = ( $is_top and !exists( $params{Datestamp} ) );
    if ( ( $ds_wanted or $ds_defaulted ) and !exists( $params{Date} ) ) {
        import Email::Date::Format;
        $self->add( "date", Email::Date::Format::email_date() );
    }

    ### Set message headers:
    my @paramz = @params;
    my $field;
    while (@paramz) {
        my ( $tag, $value ) = ( shift(@paramz), shift(@paramz) );
        my $lc_tag = lc($tag);

        ### Get tag, if a tag:
        if ( $lc_tag =~ /^-(.*)/ ) {                   ### old style, backwards-compatibility
            $field = $1;
        } elsif ( $lc_tag =~ /^(.*):$/ ) {             ### new style
            $field = $1;
        } elsif ( $KnownField{$lc_tag} or
                  $lc_tag =~ m{^(content|resent|x)-.} ){
            $field = $lc_tag;
        } else {                                          ### not a field:
            next;
        }

        ### Add it:
        $self->add( $field, $value );
    }

    ### Done!
    $self;
}

=back

=cut


#==============================
#==============================

=head2 Setting/getting headers and attributes

=over 4

=cut


#------------------------------
#
# top_level ONOFF
#
# Set/unset the top-level attributes and headers.
# This affects "MIME-Version" and "X-Mailer".

sub top_level {
    my ( $self, $onoff ) = @_;
    my $attrs = $self->{Attrs};
    if ($onoff) {
        $attrs->{'MIME-Version'} = '1.0';
        my $uses = ( @Uses ? ( "(" . join( "; ", @Uses ) . ")" ) : '' );
        $self->replace( 'X-Mailer' => "MIME::Lite $VERSION $uses" )
          unless $VANILLA;
    } else {
        delete $attrs->{'MIME-Version'};
        $self->delete('X-Mailer');
    }
}

#------------------------------

=item add TAG,VALUE

I<Instance method.>
Add field TAG with the given VALUE to the end of the header.
The TAG will be converted to all-lowercase, and the VALUE
will be made "safe" (returns will be given a trailing space).

B<Beware:> any MIME fields you "add" will override any MIME
attributes I have when it comes time to output those fields.
Normally, you will use this method to add I<non-MIME> fields:

    $msg->add("Subject" => "Hi there!");

Giving VALUE as an arrayref will cause all those values to be added.
This is only useful for special multiple-valued fields like "Received":

    $msg->add("Received" => ["here", "there", "everywhere"]

Giving VALUE as the empty string adds an invisible placeholder
to the header, which can be used to suppress the output of
the "Content-*" fields or the special  "MIME-Version" field.
When suppressing fields, you should use replace() instead of add():

    $msg->replace("Content-disposition" => "");

I<Note:> add() is probably going to be more efficient than C<replace()>,
so you're better off using it for most applications if you are
certain that you don't need to delete() the field first.

I<Note:> the name comes from Mail::Header.

=cut


sub add {
    my $self  = shift;
    my $tag   = lc(shift);
    my $value = shift;

    ### If a dangerous option, warn them:
    Carp::carp "Explicitly setting a MIME header field ($tag) is dangerous:\n"
      . "use the attr() method instead.\n"
      if ( is_mime_field($tag) && !$QUIET );

    ### Get array of clean values:
    my @vals = ( ( ref($value) and ( ref($value) eq 'ARRAY' ) )
                 ? @{$value}
                 : ( $value . '' )
    );
    map { s/\n/\n /g } @vals;

    ### Add them:
    foreach (@vals) {
        push @{ $self->{Header} }, [ $tag, $_ ];
    }
}

#------------------------------

=item attr ATTR,[VALUE]

I<Instance method.>
Set MIME attribute ATTR to the string VALUE.
ATTR is converted to all-lowercase.
This method is normally used to set/get MIME attributes:

    $msg->attr("content-type"         => "text/html");
    $msg->attr("content-type.charset" => "US-ASCII");
    $msg->attr("content-type.name"    => "homepage.html");

This would cause the final output to look something like this:

    Content-type: text/html; charset=US-ASCII; name="homepage.html"

Note that the special empty sub-field tag indicates the anonymous
first sub-field.

Giving VALUE as undefined will cause the contents of the named
subfield to be deleted.

Supplying no VALUE argument just returns the attribute's value:

    $type = $msg->attr("content-type");        ### returns "text/html"
    $name = $msg->attr("content-type.name");   ### returns "homepage.html"

=cut


sub attr {
    my ( $self, $attr, $value ) = @_;
    my $attrs = $self->{Attrs};

    $attr = lc($attr);

    ### Break attribute name up:
    my ( $tag, $subtag ) = split /\./, $attr;
    if (defined($subtag)) {
        $attrs = $self->{SubAttrs}{$tag} ||= {};
        $tag   = $subtag;
    }

    ### Set or get?
    if ( @_ > 2 ) {    ### set:
        if ( defined($value) ) {
            $attrs->{$tag} = $value;
        } else {
            delete $attrs->{$tag};
        }
    }

    ### Return current value:
    $attrs->{$tag};
}

sub _safe_attr {
    my ( $self, $attr ) = @_;
    return defined $self->{Attrs}{$attr} ? $self->{Attrs}{$attr} : '';
}

#------------------------------

=item delete TAG

I<Instance method.>
Delete field TAG with the given VALUE to the end of the header.
The TAG will be converted to all-lowercase.

    $msg->delete("Subject");

I<Note:> the name comes from Mail::Header.

=cut


sub delete {
    my $self = shift;
    my $tag  = lc(shift);

    ### Delete from the header:
    my $hdr = [];
    my $field;
    foreach $field ( @{ $self->{Header} } ) {
        push @$hdr, $field if ( $field->[0] ne $tag );
    }
    $self->{Header} = $hdr;
    $self;
}


#------------------------------

=item field_order FIELD,...FIELD

I<Class/instance method.>
Change the order in which header fields are output for this object:

    $msg->field_order('from', 'to', 'content-type', 'subject');

When used as a class method, changes the default settings for
all objects:

    MIME::Lite->field_order('from', 'to', 'content-type', 'subject');

Case does not matter: all field names will be coerced to lowercase.
In either case, supply the empty array to restore the default ordering.

=cut


sub field_order {
    my $self = shift;
    if ( ref($self) ) {
        $self->{FieldOrder} = [ map { lc($_) } @_ ];
    } else {
        @FieldOrder = map { lc($_) } @_;
    }
}

#------------------------------

=item fields

I<Instance method.>
Return the full header for the object, as a ref to an array
of C<[TAG, VALUE]> pairs, where each TAG is all-lowercase.
Note that any fields the user has explicitly set will override the
corresponding MIME fields that we would otherwise generate.
So, don't say...

    $msg->set("Content-type" => "text/html; charset=US-ASCII");

unless you want the above value to override the "Content-type"
MIME field that we would normally generate.

I<Note:> I called this "fields" because the header() method of
Mail::Header returns something different, but similar enough to
be confusing.

You can change the order of the fields: see L</field_order>.
You really shouldn't need to do this, but some people have to
deal with broken mailers.

=cut


sub fields {
    my $self = shift;
    my @fields;
    my $attrs = $self->{Attrs};
    my $sub_attrs = $self->{SubAttrs};

    ### Get a lookup-hash of all *explicitly-given* fields:
    my %explicit = map { $_->[0] => 1 } @{ $self->{Header} };

    ### Start with any MIME attributes not given explicitly:
    my $tag;
    foreach $tag ( sort keys %{ $self->{Attrs} } ) {

        ### Skip if explicit:
        next if ( $explicit{$tag} );

        # get base attr value or skip if not available
        my $value = $attrs->{$tag};
        defined $value or next;

        ### handle sub-attrs if available
        if (my $subs = $sub_attrs->{$tag}) {
            $value .= '; ' .
              join('; ', map { qq{$_="$subs->{$_}"} } sort keys %$subs);
        }

        # handle stripping \r\n now since we're not doing it in attr()
        # anymore
        $value =~ tr/\r\n//;

        ### Add to running fields;
        push @fields, [ $tag, $value ];
    }

    ### Add remaining fields (note that we duplicate the array for safety):
    foreach ( @{ $self->{Header} } ) {
        push @fields, [ @{$_} ];
    }

    ### Final step:
    ### If a suggested ordering was given, we "sort" by that ordering.
    ###    The idea is that we give each field a numeric rank, which is
    ###    (1000 * order(field)) + origposition.
    my @order = @{ $self->{FieldOrder} || [] };    ### object-specific
    @order or @order = @FieldOrder;                ### no? maybe generic
    if (@order) {                                  ### either?

        ### Create hash mapping field names to 1-based rank:
        my %rank = map { $order[$_] => ( 1 + $_ ) } ( 0 .. $#order );

        ### Create parallel array to @fields, called @ranked.
        ### It contains fields tagged with numbers like 2003, where the
        ### 3 is the original 0-based position, and 2000 indicates that
        ### we wanted ths type of field to go second.
        my @ranked = map {
            [ ( $_ + 1000 * ( $rank{ lc( $fields[$_][0] ) } || ( 2 + $#order ) ) ), $fields[$_] ]
        } ( 0 .. $#fields );

        # foreach (@ranked) {
        #     print STDERR "RANKED: $_->[0] $_->[1][0] $_->[1][1]\n";
        # }

        ### That was half the Schwartzian transform.  Here's the rest:
        @fields = map { $_->[1] }
          sort { $a->[0] <=> $b->[0] } @ranked;
    }

    ### Done!
    return \@fields;
}


#------------------------------

=item filename [FILENAME]

I<Instance method.>
Set the filename which this data will be reported as.
This actually sets both "standard" attributes.

With no argument, returns the filename as dictated by the
content-disposition.

=cut


sub filename {
    my ( $self, $filename ) = @_;
    my $sub_attrs = $self->{SubAttrs};

    if ( @_ > 1 ) {
        $sub_attrs->{'content-type'}{'name'} = $filename;
        $sub_attrs->{'content-disposition'}{'filename'} = $filename;
    }
    return $sub_attrs->{'content-disposition'}{'filename'};
}

#------------------------------

=item get TAG,[INDEX]

I<Instance method.>
Get the contents of field TAG, which might have been set
with set() or replace().  Returns the text of the field.

    $ml->get('Subject', 0);

If the optional 0-based INDEX is given, then we return the INDEX'th
occurence of field TAG.  Otherwise, we look at the context:
In a scalar context, only the first (0th) occurence of the
field is returned; in an array context, I<all> occurences are returned.

I<Warning:> this should only be used with non-MIME fields.
Behavior with MIME fields is TBD, and will raise an exception for now.

=cut


sub get {
    my ( $self, $tag, $index ) = @_;
    $tag = lc($tag);
    Carp::croak "get: can't be used with MIME fields\n" if is_mime_field($tag);

    my @all = map { ( $_->[0] eq $tag ) ? $_->[1] : () } @{ $self->{Header} };
    ( defined($index) ? $all[$index] : ( wantarray ? @all : $all[0] ) );
}

#------------------------------

=item get_length

I<Instance method.>
Recompute the content length for the message I<if the process is trivial>,
setting the "content-length" attribute as a side-effect:

    $msg->get_length;

Returns the length, or undefined if not set.

I<Note:> the content length can be difficult to compute, since it
involves assembling the entire encoded body and taking the length
of it (which, in the case of multipart messages, means freezing
all the sub-parts, etc.).

This method only sets the content length to a defined value if the
message is a singlepart with C<"binary"> encoding, I<and> the body is
available either in-core or as a simple file.  Otherwise, the content
length is set to the undefined value.

Since content-length is not a standard MIME field anyway (that's right, kids:
it's not in the MIME RFCs, it's an HTTP thing), this seems pretty fair.

=cut


#----
# Miko's note: I wasn't quite sure how to handle this, so I waited to hear
# what you think.  Given that the content-length isn't always required,
# and given the performance cost of calculating it from a file handle,
# I thought it might make more sense to add some some sort of computelength
# property. If computelength is false, then the length simply isn't
# computed.  What do you think?
#
# Eryq's reply:  I agree; for now, we can silently leave out the content-type.

sub get_length {
    my $self = shift;
    my $attrs = $self->{Attrs};

    my $is_multipart = ( $attrs->{'content-type'} =~ m{^multipart/}i );
    my $enc = lc( $attrs->{'content-transfer-encoding'} || 'binary' );
    my $length;
    if ( !$is_multipart && ( $enc eq "binary" ) ) {    ### might figure it out cheap:
        if ( defined( $self->{Data} ) ) {              ### it's in core
            $length = length( $self->{Data} );
        } elsif ( defined( $self->{FH} ) ) {           ### it's in a filehandle
            ### no-op: it's expensive, so don't bother
        } elsif ( defined( $self->{Path} ) ) {         ### it's a simple file!
            $length = ( -s $self->{Path} ) if ( -e $self->{Path} );
        }
    }
    $attrs->{'content-length'} = $length;
    return $length;
}

#------------------------------

=item parts

I<Instance method.>
Return the parts of this entity, and this entity only.
Returns empty array if this entity has no parts.

This is B<not> recursive!  Parts can have sub-parts; use
parts_DFS() to get everything.

=cut


sub parts {
    my $self = shift;
    @{ $self->{Parts} || [] };
}

#------------------------------

=item parts_DFS

I<Instance method.>
Return the list of all MIME::Lite objects included in the entity,
starting with the entity itself, in depth-first-search order.
If this object has no parts, it alone will be returned.

=cut


sub parts_DFS {
    my $self = shift;
    return ( $self, map { $_->parts_DFS } $self->parts );
}

#------------------------------

=item preamble [TEXT]

I<Instance method.>
Get/set the preamble string, assuming that this object has subparts.
Set it to undef for the default string.

=cut


sub preamble {
    my $self = shift;
    $self->{Preamble} = shift if @_;
    $self->{Preamble};
}

#------------------------------

=item replace TAG,VALUE

I<Instance method.>
Delete all occurences of fields named TAG, and add a new
field with the given VALUE.  TAG is converted to all-lowercase.

B<Beware> the special MIME fields (MIME-version, Content-*):
if you "replace" a MIME field, the replacement text will override
the I<actual> MIME attributes when it comes time to output that field.
So normally you use attr() to change MIME fields and add()/replace() to
change I<non-MIME> fields:

    $msg->replace("Subject" => "Hi there!");

Giving VALUE as the I<empty string> will effectively I<prevent> that
field from being output.  This is the correct way to suppress
the special MIME fields:

    $msg->replace("Content-disposition" => "");

Giving VALUE as I<undefined> will just cause all explicit values
for TAG to be deleted, without having any new values added.

I<Note:> the name of this method  comes from Mail::Header.

=cut


sub replace {
    my ( $self, $tag, $value ) = @_;
    $self->delete($tag);
    $self->add( $tag, $value ) if defined($value);
}


#------------------------------

=item scrub

I<Instance method.>
B<This is Alpha code.  If you use it, please let me know how it goes.>
Recursively goes through the "parts" tree of this message and tries
to find MIME attributes that can be removed.
With an array argument, removes exactly those attributes; e.g.:

    $msg->scrub(['content-disposition', 'content-length']);

Is the same as recursively doing:

    $msg->replace('Content-disposition' => '');
    $msg->replace('Content-length'      => '');

=cut


sub scrub {
    my ( $self, @a ) = @_;
    my ($expl) = @a;
    local $QUIET = 1;

    ### Scrub me:
    if ( !@a ) {    ### guess

        ### Scrub length always:
        $self->replace( 'content-length', '' );

        ### Scrub disposition if no filename, or if content-type has same info:
        if ( !$self->_safe_attr('content-disposition.filename')
             || $self->_safe_attr('content-type.name') )
        {
            $self->replace( 'content-disposition', '' );
        }

        ### Scrub encoding if effectively unencoded:
        if ( $self->_safe_attr('content-transfer-encoding') =~ /^(7bit|8bit|binary)$/i ) {
            $self->replace( 'content-transfer-encoding', '' );
        }

        ### Scrub charset if US-ASCII:
        if ( $self->_safe_attr('content-type.charset') =~ /^(us-ascii)/i ) {
            $self->attr( 'content-type.charset' => undef );
        }

        ### TBD: this is not really right for message/digest:
        if (     ( keys %{ $self->{Attrs}{'content-type'} } == 1 )
             and ( $self->_safe_attr('content-type') eq 'text/plain' ) )
        {
            $self->replace( 'content-type', '' );
        }
    } elsif ( $expl and ( ref($expl) eq 'ARRAY' ) ) {
        foreach ( @{$expl} ) { $self->replace( $_, '' ); }
    }

    ### Scrub my kids:
    foreach ( @{ $self->{Parts} } ) { $_->scrub(@a); }
}

=back

=cut


#==============================
#==============================

=head2 Setting/getting message data

=over 4

=cut


#------------------------------

=item binmode [OVERRIDE]

I<Instance method.>
With no argument, returns whether or not it thinks that the data
(as given by the "Path" argument of C<build()>) should be read using
binmode() (for example, when C<read_now()> is invoked).

The default behavior is that any content type other than
C<text/*> or C<message/*> is binmode'd; this should in general work fine.

With a defined argument, this method sets an explicit "override"
value.  An undefined argument unsets the override.
The new current value is returned.

=cut


sub binmode {
    my $self = shift;
    $self->{Binmode} = shift if (@_);    ### argument? set override
    return ( defined( $self->{Binmode} )
             ? $self->{Binmode}
             : ( $self->{Attrs}{"content-type"} !~ m{^(text|message)/}i )
    );
}

#------------------------------

=item data [DATA]

I<Instance method.>
Get/set the literal DATA of the message.  The DATA may be
either a scalar, or a reference to an array of scalars (which
will simply be joined).

I<Warning:> setting the data causes the "content-length" attribute
to be recomputed (possibly to nothing).

=cut


sub data {
    my $self = shift;
    if (@_) {
        $self->{Data} = ( ( ref( $_[0] ) eq 'ARRAY' ) ? join( '', @{ $_[0] } ) : $_[0] );
        $self->get_length;
    }
    $self->{Data};
}

#------------------------------

=item fh [FILEHANDLE]

I<Instance method.>
Get/set the FILEHANDLE which contains the message data.

Takes a filehandle as an input and stores it in the object.
This routine is similar to path(); one important difference is that
no attempt is made to set the content length.

=cut


sub fh {
    my $self = shift;
    $self->{FH} = shift if @_;
    $self->{FH};
}

#------------------------------

=item path [PATH]

I<Instance method.>
Get/set the PATH to the message data.

I<Warning:> setting the path recomputes any existing "content-length" field,
and re-sets the "filename" (to the last element of the path if it
looks like a simple path, and to nothing if not).

=cut


sub path {
    my $self = shift;
    if (@_) {

        ### Set the path, and invalidate the content length:
        $self->{Path} = shift;

        ### Re-set filename, extracting it from path if possible:
        my $filename;
        if ( $self->{Path} and ( $self->{Path} !~ /\|$/ ) ) {    ### non-shell path:
            ( $filename = $self->{Path} ) =~ s/^<//;

            ### Consult File::Basename, maybe:
            if ($HaveFileBasename) {
                $filename = File::Basename::basename($filename);
            } else {
                ($filename) = ( $filename =~ m{([^\/]+)\Z} );
            }
        }
        $self->filename($filename);

        ### Reset the length:
        $self->get_length;
    }
    $self->{Path};
}

#------------------------------

=item resetfh [FILEHANDLE]

I<Instance method.>
Set the current position of the filehandle back to the beginning.
Only applies if you used "FH" in build() or attach() for this message.

Returns false if unable to reset the filehandle (since not all filehandles
are seekable).

=cut


#----
# Miko's note: With the Data and Path, the same data could theoretically
# be reused.  However, file handles need to be reset to be reused,
# so I added this routine.
#
# Eryq reply: beware... not all filehandles are seekable (think about STDIN)!

sub resetfh {
    my $self = shift;
    seek( $self->{FH}, 0, 0 );
}

#------------------------------

=item read_now

I<Instance method.>
Forces data from the path/filehandle (as specified by C<build()>)
to be read into core immediately, just as though you had given it
literally with the C<Data> keyword.

Note that the in-core data will always be used if available.

Be aware that everything is slurped into a giant scalar: you may not want
to use this if sending tar files!  The benefit of I<not> reading in the data
is that very large files can be handled by this module if left on disk
until the message is output via C<print()> or C<print_body()>.

=cut


sub read_now {
    my $self = shift;
    local $/ = undef;

    if ( $self->{FH} ) {    ### data from a filehandle:
        my $chunk;
        my @chunks;
        CORE::binmode( $self->{FH} ) if $self->binmode;
        while ( read( $self->{FH}, $chunk, 1024 ) ) {
            push @chunks, $chunk;
        }
        $self->{Data} = join '', @chunks;
    } elsif ( $self->{Path} ) {    ### data from a path:
        open SLURP, $self->{Path} or Carp::croak "open $self->{Path}: $!\n";
        CORE::binmode(SLURP) if $self->binmode;
        $self->{Data} = <SLURP>;    ### sssssssssssssslurp...
        close SLURP;                ### ...aaaaaaaaahhh!
    }
}

#------------------------------

=item sign PARAMHASH

I<Instance method.>
Sign the message.  This forces the message to be read into core,
after which the signature is appended to it.

=over 4

=item Data

As in C<build()>: the literal signature data.
Can be either a scalar or a ref to an array of scalars.

=item Path

As in C<build()>: the path to the file.

=back

If no arguments are given, the default is:

    Path => "$ENV{HOME}/.signature"

The content-length is recomputed.

=cut


sub sign {
    my $self   = shift;
    my %params = @_;

    ### Default:
    @_ or $params{Path} = "$ENV{HOME}/.signature";

    ### Force message in-core:
    defined( $self->{Data} ) or $self->read_now;

    ### Load signature:
    my $sig;
    if ( !defined( $sig = $params{Data} ) ) {    ### not given explicitly:
        local $/ = undef;
        open SIG, $params{Path} or Carp::croak "open sig $params{Path}: $!\n";
        $sig = <SIG>;                            ### sssssssssssssslurp...
        close SIG;                               ### ...aaaaaaaaahhh!
    }
    $sig = join( '', @$sig ) if ( ref($sig) and ( ref($sig) eq 'ARRAY' ) );

    ### Append, following Internet conventions:
    $self->{Data} .= "\n-- \n$sig";

    ### Re-compute length:
    $self->get_length;
    1;
}

#------------------------------
#
# =item suggest_encoding CONTENTTYPE
#
# I<Class/instance method.>
# Based on the CONTENTTYPE, return a good suggested encoding.
# C<text> and C<message> types have their bodies scanned line-by-line
# for 8-bit characters and long lines; lack of either means that the
# message is 7bit-ok.  Other types are chosen independent of their body:
#
#    Major type:       7bit ok?    Suggested encoding:
#    ------------------------------------------------------------
#    text              yes         7bit
#                      no          quoted-printable
#                      unknown     binary
#
#    message           yes         7bit
#                      no          binary
#                      unknown     binary
#
#    multipart         n/a         binary (in case some parts are not ok)
#
#    (other)           n/a         base64
#
#=cut

sub suggest_encoding {
    my ( $self, $ctype ) = @_;
    $ctype = lc($ctype);

    ### Consult MIME::Types, maybe:
    if ($HaveMimeTypes) {

        ### Mappings contain [suffix,mimetype,encoding]
        my @mappings = MIME::Types::by_mediatype($ctype);
        if ( scalar(@mappings) ) {
            ### Just pick the first one:
            my ( $suffix, $mimetype, $encoding ) = @{ $mappings[0] };
            if (    $encoding
                 && $encoding =~ /^(base64|binary|[78]bit|quoted-printable)$/i )
            {
                return lc($encoding);    ### sanity check
            }
        }
    }

    ### If we got here, then MIME::Types was no help.
    ### Extract major type:
    my ($type) = split '/', $ctype;
    if ( ( $type eq 'text' ) || ( $type eq 'message' ) ) {    ### scan message body?
        return 'binary';
    } else {
        return ( $type eq 'multipart' ) ? 'binary' : 'base64';
    }
}

#------------------------------
#
# =item suggest_type PATH
#
# I<Class/instance method.>
# Suggest the content-type for this attached path.
# We always fall back to "application/octet-stream" if no good guess
# can be made, so don't use this if you don't mean it!
#
sub suggest_type {
    my ( $self, $path ) = @_;

    ### If there's no path, bail:
    $path or return 'application/octet-stream';

    ### Consult MIME::Types, maybe:
    if ($HaveMimeTypes) {

        # Mappings contain [mimetype,encoding]:
        my ( $mimetype, $encoding ) = MIME::Types::by_suffix($path);
        return $mimetype if ( $mimetype && $mimetype =~ /^\S+\/\S+$/ );    ### sanity check
    }
    ### If we got here, then MIME::Types was no help.
    ### The correct thing to fall back to is the most-generic content type:
    return 'application/octet-stream';
}

#------------------------------

=item verify_data

I<Instance method.>
Verify that all "paths" to attached data exist, recursively.
It might be a good idea for you to do this before a print(), to
prevent accidental partial output if a file might be missing.
Raises exception if any path is not readable.

=cut


sub verify_data {
    my $self = shift;

    ### Verify self:
    my $path = $self->{Path};
    if ( $path and ( $path !~ /\|$/ ) ) {    ### non-shell path:
        $path =~ s/^<//;
        ( -r $path ) or die "$path: not readable\n";
    }

    ### Verify parts:
    foreach my $part ( @{ $self->{Parts} } ) { $part->verify_data }
    1;
}

=back

=cut


#==============================
#==============================

=head2 Output

=over 4

=cut


#------------------------------

=item print [OUTHANDLE]

I<Instance method.>
Print the message to the given output handle, or to the currently-selected
filehandle if none was given.

All OUTHANDLE has to be is a filehandle (possibly a glob ref), or
any object that responds to a print() message.

=cut


sub print {
    my ( $self, $out ) = @_;

    ### Coerce into a printable output handle:
    $out = MIME::Lite::IO_Handle->wrap($out);

    ### Output head, separator, and body:
    $self->verify_data if $AUTO_VERIFY;    ### prevents missing parts!
    $out->print( $self->header_as_string, "\n" );
    $self->print_body($out);
}

#------------------------------
#
# print_for_smtp
#
# Instance method, private.
# Print, but filter out the topmost "Bcc" field.
# This is because qmail apparently doesn't do this for us!
#
sub print_for_smtp {
    my ( $self, $out ) = @_;

    ### Coerce into a printable output handle:
    $out = MIME::Lite::IO_Handle->wrap($out);

    ### Create a safe head:
    my @fields = grep { $_->[0] ne 'bcc' } @{ $self->fields };
    my $header = $self->fields_as_string( \@fields );

    ### Output head, separator, and body:
    $out->print( $header, "\n" );
    $self->print_body( $out, '1' );
}

#------------------------------

=item print_body [OUTHANDLE] [IS_SMTP]

I<Instance method.>
Print the body of a message to the given output handle, or to
the currently-selected filehandle if none was given.

All OUTHANDLE has to be is a filehandle (possibly a glob ref), or
any object that responds to a print() message.

B<Fatal exception> raised if unable to open any of the input files,
or if a part contains no data, or if an unsupported encoding is
encountered.

IS_SMPT is a special option to handle SMTP mails a little more
intelligently than other send mechanisms may require. Specifically this
ensures that the last byte sent is NOT '\n' (octal \012) if the last two
bytes are not '\r\n' (\015\012) as this will cause some SMTP servers to
hang.

=cut


sub print_body {
    my ( $self, $out, $is_smtp ) = @_;
    my $attrs = $self->{Attrs};
    my $sub_attrs = $self->{SubAttrs};

    ### Coerce into a printable output handle:
    $out = MIME::Lite::IO_Handle->wrap($out);

    ### Output either the body or the parts.
    ###   Notice that we key off of the content-type!  We expect fewer
    ###   accidents that way, since the syntax will always match the MIME type.
    my $type = $attrs->{'content-type'};
    if ( $type =~ m{^multipart/}i ) {
        my $boundary = $sub_attrs->{'content-type'}{'boundary'};

        ### Preamble:
        $out->print( defined( $self->{Preamble} )
                     ? $self->{Preamble}
                     : "This is a multi-part message in MIME format.\n"
        );

        ### Parts:
        my $part;
        foreach $part ( @{ $self->{Parts} } ) {
            $out->print("\n--$boundary\n");
            $part->print($out);
        }

        ### Epilogue:
        $out->print("\n--$boundary--\n\n");
    } elsif ( $type =~ m{^message/} ) {
        my @parts = @{ $self->{Parts} };

        ### It's a toss-up; try both data and parts:
        if ( @parts == 0 ) { $self->print_simple_body( $out, $is_smtp ) }
        elsif ( @parts == 1 ) { $parts[0]->print($out) }
        else { Carp::croak "can't handle message with >1 part\n"; }
    } else {
        $self->print_simple_body( $out, $is_smtp );
    }
    1;
}

#------------------------------
#
# print_simple_body [OUTHANDLE]
#
# I<Instance method, private.>
# Print the body of a simple singlepart message to the given
# output handle, or to the currently-selected filehandle if none
# was given.
#
# Note that if you want to print "the portion after
# the header", you don't want this method: you want
# L<print_body()|/print_body>.
#
# All OUTHANDLE has to be is a filehandle (possibly a glob ref), or
# any object that responds to a print() message.
#
# B<Fatal exception> raised if unable to open any of the input files,
# or if a part contains no data, or if an unsupported encoding is
# encountered.
#
sub print_simple_body {
    my ( $self, $out, $is_smtp ) = @_;
    my $attrs = $self->{Attrs};

    ### Coerce into a printable output handle:
    $out = MIME::Lite::IO_Handle->wrap($out);

    ### Get content-transfer-encoding:
    my $encoding = uc( $attrs->{'content-transfer-encoding'} );
    warn "M::L >>> Encoding using $encoding, is_smtp=" . ( $is_smtp || 0 ) . "\n"
      if $MIME::Lite::DEBUG;

    ### Notice that we don't just attempt to slurp the data in from a file:
    ### by processing files piecemeal, we still enable ourselves to prepare
    ### very large MIME messages...

    ### Is the data in-core?  If so, blit it out...
    if ( defined( $self->{Data} ) ) {
      DATA:
        {
            local $_ = $encoding;

            /^BINARY$/ and do {
                $is_smtp and $self->{Data} =~ s/(?!\r)\n\z/\r/;
                $out->print( $self->{Data} );
                last DATA;
            };
            /^8BIT$/ and do {
                $out->print( encode_8bit( $self->{Data} ) );
                last DATA;
            };
            /^7BIT$/ and do {
                $out->print( encode_7bit( $self->{Data} ) );
                last DATA;
            };
            /^QUOTED-PRINTABLE$/ and do {
                ### UNTAINT since m//mg on tainted data loops forever:
                my ($untainted) = ( $self->{Data} =~ m/\A(.*)\Z/s );

                ### Encode it line by line:
                while ( $untainted =~ m{^(.*[\r\n]*)}smg ) {
                    ### have to do it line by line...
                    my $line = $1; # copy to avoid weird bug; rt 39334
                    $out->print( encode_qp($line) );
                }
                last DATA;
            };
            /^BASE64/ and do {
                $out->print( encode_base64( $self->{Data} ) );
                last DATA;
            };
            Carp::croak "unsupported encoding: `$_'\n";
        }
    }

    ### Else, is the data in a file?  If so, output piecemeal...
    ###    Miko's note: this routine pretty much works the same with a path
    ###    or a filehandle. the only difference in behaviour is that it does
    ###    not attempt to open anything if it already has a filehandle
    elsif ( defined( $self->{Path} ) || defined( $self->{FH} ) ) {
        no strict 'refs';    ### in case FH is not an object
        my $DATA;

        ### Open file if necessary:
        if ( defined( $self->{Path} ) ) {
            $DATA = new FileHandle || Carp::croak "can't get new filehandle\n";
            $DATA->open("$self->{Path}")
              or Carp::croak "open $self->{Path}: $!\n";
        } else {
            $DATA = $self->{FH};
        }
        CORE::binmode($DATA) if $self->binmode;

        ### Encode piece by piece:
      PATH:
        {
            local $_ = $encoding;

            /^BINARY$/ and do {
                my $last = "";
                while ( read( $DATA, $_, 2048 ) ) {
                    $out->print($last) if length $last;
                    $last = $_;
                }
                if ( length $last ) {
                    $is_smtp and $last =~ s/(?!\r)\n\z/\r/;
                    $out->print($last);
                }
                last PATH;
            };
            /^8BIT$/ and do {
                $out->print( encode_8bit($_) ) while (<$DATA>);
                last PATH;
            };
            /^7BIT$/ and do {
                $out->print( encode_7bit($_) ) while (<$DATA>);
                last PATH;
            };
            /^QUOTED-PRINTABLE$/ and do {
                $out->print( encode_qp($_) ) while (<$DATA>);
                last PATH;
            };
            /^BASE64$/ and do {
                $out->print( encode_base64($_) ) while ( read( $DATA, $_, 45 ) );
                last PATH;
            };
            Carp::croak "unsupported encoding: `$_'\n";
        }

        ### Close file:
        close $DATA if defined( $self->{Path} );
    }

    else {
        Carp::croak "no data in this part\n";
    }
    1;
}

#------------------------------

=item print_header [OUTHANDLE]

I<Instance method.>
Print the header of the message to the given output handle,
or to the currently-selected filehandle if none was given.

All OUTHANDLE has to be is a filehandle (possibly a glob ref), or
any object that responds to a print() message.

=cut


sub print_header {
    my ( $self, $out ) = @_;

    ### Coerce into a printable output handle:
    $out = MIME::Lite::IO_Handle->wrap($out);

    ### Output the header:
    $out->print( $self->header_as_string );
    1;
}

#------------------------------

=item as_string

I<Instance method.>
Return the entire message as a string, with a header and an encoded body.

=cut


sub as_string {
    my $self = shift;
    my $buf  = "";
    my $io   = ( wrap MIME::Lite::IO_Scalar \$buf);
    $self->print($io);
    return $buf;
}
*stringify = \&as_string;    ### backwards compatibility
*stringify = \&as_string;    ### ...twice to avoid warnings :)

#------------------------------

=item body_as_string

I<Instance method.>
Return the encoded body as a string.
This is the portion after the header and the blank line.

I<Note:> actually prepares the body by "printing" to a scalar.
Proof that you can hand the C<print*()> methods any blessed object
that responds to a C<print()> message.

=cut


sub body_as_string {
    my $self = shift;
    my $buf  = "";
    my $io   = ( wrap MIME::Lite::IO_Scalar \$buf);
    $self->print_body($io);
    return $buf;
}
*stringify_body = \&body_as_string;    ### backwards compatibility
*stringify_body = \&body_as_string;    ### ...twice to avoid warnings :)

#------------------------------
#
# fields_as_string FIELDS
#
# PRIVATE!  Return a stringified version of the given header
# fields, where FIELDS is an arrayref like that returned by fields().
#
sub fields_as_string {
    my ( $self, $fields ) = @_;
    my $out = "";
    foreach (@$fields) {
        my ( $tag, $value ) = @$_;
        next if ( $value eq '' );         ### skip empties
        $tag =~ s/\b([a-z])/uc($1)/ge;    ### make pretty
        $tag =~ s/^mime-/MIME-/i;         ### even prettier
        $out .= "$tag: $value\n";
    }
    return $out;
}

#------------------------------

=item header_as_string

I<Instance method.>
Return the header as a string.

=cut


sub header_as_string {
    my $self = shift;
    $self->fields_as_string( $self->fields );
}
*stringify_header = \&header_as_string;    ### backwards compatibility
*stringify_header = \&header_as_string;    ### ...twice to avoid warnings :)

=back

=cut


#==============================
#==============================

=head2 Sending

=over 4

=cut


#------------------------------

=item send

=item send HOW, HOWARGS...

I<Class/instance method.>
This is the principal method for sending mail, and for configuring
how mail will be sent.

I<As a class method> with a HOW argument and optional HOWARGS, it sets
the default sending mechanism that the no-argument instance method
will use.  The HOW is a facility name (B<see below>),
and the HOWARGS is interpreted by the facilty.
The class method returns the previous HOW and HOWARGS as an array.

    MIME::Lite->send('sendmail', "d:\\programs\\sendmail.exe");
    ...
    $msg = MIME::Lite->new(...);
    $msg->send;

I<As an instance method with arguments>
(a HOW argument and optional HOWARGS), sends the message in the
requested manner; e.g.:

    $msg->send('sendmail', "d:\\programs\\sendmail.exe");

I<As an instance method with no arguments,> sends the
message by the default mechanism set up by the class method.
Returns whatever the mail-handling routine returns: this
should be true on success, false/exception on error:

    $msg = MIME::Lite->new(From=>...);
    $msg->send || die "you DON'T have mail!";

On Unix systems (or rather non-Win32 systems), the default
setting is equivalent to:

    MIME::Lite->send("sendmail", "/usr/lib/sendmail -t -oi -oem");

On Win32 systems the default setting is equivalent to:

    MIME::Lite->send("smtp");

The assumption is that on Win32 your site/lib/Net/libnet.cfg
file will be preconfigured to use the appropriate SMTP
server. See below for configuring for authentication.

There are three facilities:

=over 4

=item "sendmail", ARGS...

Send a message by piping it into the "sendmail" command.
Uses the L<send_by_sendmail()|/send_by_sendmail> method, giving it the ARGS.
This usage implements (and deprecates) the C<sendmail()> method.

=item "smtp", [HOSTNAME, [NAMEDPARMS] ]

Send a message by SMTP, using optional HOSTNAME as SMTP-sending host.
L<Net::SMTP> will be required.  Uses the L<send_by_smtp()|/send_by_smtp>
method. Any additional arguments passed in will also be passed through to
send_by_smtp.  This is useful for things like mail servers requiring
authentication where you can say something like the following

  MIME::Lite->send('smtp', $host, AuthUser=>$user, AuthPass=>$pass);

which will configure things so future uses of

  $msg->send();

do the right thing.

=item "sub", \&SUBREF, ARGS...

Sends a message MSG by invoking the subroutine SUBREF of your choosing,
with MSG as the first argument, and ARGS following.

=back

I<For example:> let's say you're on an OS which lacks the usual Unix
"sendmail" facility, but you've installed something a lot like it, and
you need to configure your Perl script to use this "sendmail.exe" program.
Do this following in your script's setup:

    MIME::Lite->send('sendmail', "d:\\programs\\sendmail.exe");

Then, whenever you need to send a message $msg, just say:

    $msg->send;

That's it.  Now, if you ever move your script to a Unix box, all you
need to do is change that line in the setup and you're done.
All of your $msg-E<gt>send invocations will work as expected.

After sending, the method last_send_successful() can be used to determine
if the send was successful or not.

=cut


sub send {
    my $self = shift;
    my $meth = shift;

    if ( ref($self) ) {    ### instance method:
        my ( $method, @args );
        if (@_) {          ### args; use them just this once
            $method = 'send_by_' . $meth;
            @args   = @_;
        } else {           ### no args; use defaults
            $method = "send_by_$Sender";
            @args   = @{ $SenderArgs{$Sender} || [] };
        }
        $self->verify_data if $AUTO_VERIFY;    ### prevents missing parts!
        Carp::croak "Unknown send method '$meth'" unless $self->can($method);
        return $self->$method(@args);
    } else {                                   ### class method:
        if (@_) {
            my @old = ( $Sender, @{ $SenderArgs{$Sender} } );
            $Sender              = $meth;
            $SenderArgs{$Sender} = [@_];       ### remaining args
            return @old;
        } else {
            Carp::croak "class method send must have HOW... arguments\n";
        }
    }
}


#------------------------------

=item send_by_sendmail SENDMAILCMD

=item send_by_sendmail PARAM=>VALUE, ARRAY, HASH...

I<Instance method.>
Send message via an external "sendmail" program
(this will probably only work out-of-the-box on Unix systems).

Returns true on success, false or exception on error.

You can specify the program and all its arguments by giving a single
string, SENDMAILCMD.  Nothing fancy is done; the message is simply
piped in.

However, if your needs are a little more advanced, you can specify
zero or more of the following PARAM/VALUE pairs (or a reference to hash
or array of such arguments as well as any combination thereof); a
Unix-style, taint-safe "sendmail" command will be constructed for you:

=over 4

=item Sendmail

Full path to the program to use.
Default is "/usr/lib/sendmail".

=item BaseArgs

Ref to the basic array of arguments we start with.
Default is C<["-t", "-oi", "-oem"]>.

=item SetSender

Unless this is I<explicitly> given as false, we attempt to automatically
set the C<-f> argument to the first address that can be extracted from
the "From:" field of the message (if there is one).

I<What is the -f, and why do we use it?>
Suppose we did I<not> use C<-f>, and you gave an explicit "From:"
field in your message: in this case, the sendmail "envelope" would
indicate the I<real> user your process was running under, as a way
of preventing mail forgery.  Using the C<-f> switch causes the sender
to be set in the envelope as well.

I<So when would I NOT want to use it?>
If sendmail doesn't regard you as a "trusted" user, it will permit
the C<-f> but also add an "X-Authentication-Warning" header to the message
to indicate a forged envelope.  To avoid this, you can either
(1) have SetSender be false, or
(2) make yourself a trusted user by adding a C<T> configuration
    command to your I<sendmail.cf> file
    (e.g.: C<Teryq> if the script is running as user "eryq").

=item FromSender

If defined, this is identical to setting SetSender to true,
except that instead of looking at the "From:" field we use
the address given by this option.
Thus:

    FromSender => 'me@myhost.com'

=back

After sending, the method last_send_successful() can be used to determine
if the send was successful or not.

=cut

sub _unfold_stupid_params {
  my $self = shift;

  my %p;
  STUPID_PARAM: for (my $i = 0; $i < @_; $i++) { ## no critic Loop
    my $item = $_[$i];
    if (not ref $item) {
      $p{ $item } = $_[ ++$i ];
    } elsif (UNIVERSAL::isa($item, 'HASH')) {
      $p{ $_ } = $item->{ $_ } for keys %$item;
    } elsif (UNIVERSAL::isa($item, 'ARRAY')) {
      for (my $j = 0; $j < @$item; $j += 2) {
        $p{ $item->[ $j ] } = $item->[ $j + 1 ];
      }
    }
  }

  return %p;
}

sub send_by_sendmail {
    my $self = shift;
    my $return;
    if ( @_ == 1 and !ref $_[0] ) {
        ### Use the given command...
        my $sendmailcmd = shift @_;
        Carp::croak "No sendmail command available" unless $sendmailcmd;

        ### Do it:
        local *SENDMAIL;
        open SENDMAIL, "|$sendmailcmd" or Carp::croak "open |$sendmailcmd: $!\n";
        $self->print( \*SENDMAIL );
        close SENDMAIL;
        $return = ( ( $? >> 8 ) ? undef: 1 );
    } else {    ### Build the command...
        my %p = $self->_unfold_stupid_params(@_);

        $p{Sendmail} = $SENDMAIL unless defined $p{Sendmail};

        ### Start with the command and basic args:
        my @cmd = ( $p{Sendmail}, @{ $p{BaseArgs} || [ '-t', '-oi', '-oem' ] } );

        ### See if we are forcibly setting the sender:
        $p{SetSender} ||= defined( $p{FromSender} );

        ### Add the -f argument, unless we're explicitly told NOT to:
        if ( $p{SetSender} ) {
            my $from = $p{FromSender} || ( $self->get('From') )[0];
            if ($from) {
                my ($from_addr) = extract_full_addrs($from);
                push @cmd, "-f$from_addr" if $from_addr;
            }
        }

        ### Open the command in a taint-safe fashion:
        my $pid = open SENDMAIL, "|-";
        defined($pid) or die "open of pipe failed: $!\n";
        if ( !$pid ) {    ### child
            exec(@cmd) or die "can't exec $p{Sendmail}: $!\n";
            ### NOTREACHED
        } else {          ### parent
            $self->print( \*SENDMAIL );
            close SENDMAIL || die "error closing $p{Sendmail}: $! (exit $?)\n";
            $return = 1;
        }
    }
    return $self->{last_send_successful} = $return;
}

#------------------------------

=item send_by_smtp HOST, ARGS...

=item send_by_smtp REF, HOST, ARGS

I<Instance method.>
Send message via SMTP, using Net::SMTP -- which will be required for this
feature.

HOST is the name of SMTP server to connect to, or undef to have
L<Net::SMTP|Net::SMTP> use the defaults in Libnet.cfg.

ARGS are a list of key value pairs which may be selected from the list
below. Many of these are just passed through to specific
L<Net::SMTP|Net::SMTP> commands and you should review that module for
details.

Please see L<Good-vs-bad email addresses with send_by_smtp()|/Good-vs-bad email addresses with send_by_smtp()>

=over 4

=item Hello

=item LocalAddr

=item LocalPort

=item Timeout

=item Port

=item ExactAddresses

=item Debug

See L<Net::SMTP::new()|Net::SMTP/"mail"> for details.

=item Size

=item Return

=item Bits

=item Transaction

=item Envelope

See L<Net::SMTP::mail()|Net::SMTP/mail> for details.

=item SkipBad

If true doesnt throw an error when multiple email addresses are provided
and some are not valid. See L<Net::SMTP::recipient()|Net::SMTP/recipient>
for details.

=item AuthUser

Authenticate with L<Net::SMTP::auth()|Net::SMTP/auth> using this username.

=item AuthPass

Authenticate with L<Net::SMTP::auth()|Net::SMTP/auth> using this password.

=item NoAuth

Normally if AuthUser and AuthPass are defined MIME::Lite will attempt to
use them with the L<Net::SMTP::auth()|Net::SMTP/auth> command to
authenticate the connection, however if this value is true then no
authentication occurs.

=item To

Sets the addresses to send to. Can be a string or a reference to an
array of strings. Normally this is extracted from the To: (and Cc: and
Bcc: fields if $AUTO_CC is true).

This value overrides that.

=item From

Sets the email address to send from. Normally this value is extracted
from the Return-Path: or From: field of the mail itself (in that order).

This value overides that.

=back

I<Returns:>
True on success, croaks with an error message on failure.

After sending, the method last_send_successful() can be used to determine
if the send was successful or not.

=cut


# Derived from work by Andrew McRae. Version 0.2  anm  09Sep97
# Copyright 1997 Optimation New Zealand Ltd.
# May be modified/redistributed under the same terms as Perl.

# external opts
my @_mail_opts     = qw( Size Return Bits Transaction Envelope );
my @_recip_opts    = qw( SkipBad );
my @_net_smtp_opts = qw( Hello LocalAddr LocalPort Timeout
                         Port ExactAddresses Debug );
# internal:  qw( NoAuth AuthUser AuthPass To From Host);

sub __opts {
    my $args=shift;
    return map { exists $args->{$_} ? ( $_ => $args->{$_} ) : () } @_;
}

sub send_by_smtp {
    require Net::SMTP;
    my ($self,$hostname,%args)  = @_;
    # We may need the "From:" and "To:" headers to pass to the
    # SMTP mailer also.
    $self->{last_send_successful}=0;

    my @hdr_to = extract_only_addrs( scalar $self->get('To') );
    if ($AUTO_CC) {
        foreach my $field (qw(Cc Bcc)) {
            push @hdr_to, extract_only_addrs($_) for $self->get($field);
        }
    }
    Carp::croak "send_by_smtp: nobody to send to for host '$hostname'?!\n"
        unless @hdr_to;

    $args{To} ||= \@hdr_to;
    $args{From} ||= extract_only_addrs( scalar $self->get('Return-Path') );
    $args{From} ||= extract_only_addrs( scalar $self->get('From') ) ;

    # Create SMTP client.
    # MIME::Lite::SMTP is just a wrapper giving a print method
    # to the SMTP object.

    my %opts = __opts(\%args, @_net_smtp_opts);
    my $smtp = MIME::Lite::SMTP->new( $hostname, %opts )
      or Carp::croak "SMTP Failed to connect to mail server: $!\n";

    # Possibly authenticate
    if ( defined $args{AuthUser} and defined $args{AuthPass}
         and !$args{NoAuth} )
    {
        if ($smtp->supports('AUTH',500,["Command unknown: 'AUTH'"])) {
            $smtp->auth( $args{AuthUser}, $args{AuthPass} )
                or die "SMTP auth() command failed: $!\n"
                   . $smtp->message . "\n";
        } else {
            die "SMTP auth() command not supported on $hostname\n";
        }
    }

    # Send the mail command
    %opts = __opts( \%args, @_mail_opts);
    $smtp->mail( $args{From}, %opts ? \%opts : () )
      or die "SMTP mail() command failed: $!\n"
             . $smtp->message . "\n";

    # Send the recipients command
    %opts = __opts( \%args, @_recip_opts);
    $smtp->recipient( @{ $args{To} }, %opts ? \%opts : () )
      or die "SMTP recipient() command failed: $!\n"
             . $smtp->message . "\n";

    # Send the data
    $smtp->data()
      or die "SMTP data() command failed: $!\n"
             . $smtp->message . "\n";
    $self->print_for_smtp($smtp);

    # Finish the mail
    $smtp->dataend()
      or Carp::croak "Net::CMD (Net::SMTP) DATAEND command failed.\n"
      . "Last server message was:"
      . $smtp->message
      . "This probably represents a problem with newline encoding ";

    # terminate the session
    $smtp->quit;

    return $self->{last_send_successful} = 1;
}

=item send_by_testfile FILENAME

I<Instance method.>
Print message to a file (namely FILENAME), which will default to
mailer.testfile
If file exists, message will be appended.

=cut

sub send_by_testfile {
  my $self = shift;

  ### Use the default filename...
  my $filename = 'mailer.testfile';

  if ( @_ == 1 and !ref $_[0] ) {
    ### Use the given filename if given...
    $filename = shift @_;
    Carp::croak "no filename given to send_by_testfile" unless $filename;
  }

  ### Do it:
  local *FILE;
  open FILE, ">> $filename" or Carp::croak "open $filename: $!\n";
  $self->print( \*FILE );
  close FILE;
  my $return = ( ( $? >> 8 ) ? undef: 1 );

  return $self->{last_send_successful} = $return;
}

=item last_send_successful

This method will return TRUE if the last send() or send_by_XXX() method call was
successful. It will return defined but false if it was not successful, and undefined
if the object had not been used to send yet.

=cut


sub last_send_successful {
    my $self = shift;
    return $self->{last_send_successful};
}


### Provided by Andrew McRae. Version 0.2  anm  09Sep97
### Copyright 1997 Optimation New Zealand Ltd.
### May be modified/redistributed under the same terms as Perl.
### Aditional changes by Yves.
### Until 3.01_03 this was send_by_smtp()
sub send_by_smtp_simple {
    my ( $self, @args ) = @_;
    $self->{last_send_successful} = 0;
    ### We need the "From:" and "To:" headers to pass to the SMTP mailer:
    my $hdr = $self->fields();

    my $from_header = $self->get('From');
    my ($from) = extract_only_addrs($from_header);

    warn "M::L>>> $from_header => $from" if $MIME::Lite::DEBUG;


    my $to = $self->get('To');

    ### Sanity check:
    defined($to)
        or Carp::croak "send_by_smtp: missing 'To:' address\n";

    ### Get the destinations as a simple array of addresses:
    my @to_all = extract_only_addrs($to);
    if ($AUTO_CC) {
        foreach my $field (qw(Cc Bcc)) {
            my $value = $self->get($field);
            push @to_all, extract_only_addrs($value)
                if defined($value);
        }
    }

    ### Create SMTP client:
    require Net::SMTP;
    my $smtp = MIME::Lite::SMTP->new(@args)
      or Carp::croak("Failed to connect to mail server: $!\n");
    $smtp->mail($from)
      or Carp::croak( "SMTP MAIL command failed: $!\n" . $smtp->message . "\n" );
    $smtp->to(@to_all)
      or Carp::croak( "SMTP RCPT command failed: $!\n" . $smtp->message . "\n" );
    $smtp->data()
      or Carp::croak( "SMTP DATA command failed: $!\n" . $smtp->message . "\n" );

    ### MIME::Lite can print() to anything with a print() method:
    $self->print_for_smtp($smtp);

    $smtp->dataend()
      or Carp::croak(   "Net::CMD (Net::SMTP) DATAEND command failed.\n"
                      . "Last server message was:"
                      . $smtp->message
                      . "This probably represents a problem with newline encoding " );
    $smtp->quit;
    $self->{last_send_successful} = 1;
    1;
}

#------------------------------
#
# send_by_sub [\&SUBREF, [ARGS...]]
#
# I<Instance method, private.>
# Send the message via an anonymous subroutine.
#
sub send_by_sub {
    my ( $self, $subref, @args ) = @_;
    $self->{last_send_successful} = &$subref( $self, @args );

}

#------------------------------

=item sendmail COMMAND...

I<Class method, DEPRECATED.>
Declare the sender to be "sendmail", and set up the "sendmail" command.
I<You should use send() instead.>

=cut


sub sendmail {
    my $self = shift;
    $self->send( 'sendmail', join( ' ', @_ ) );
}

=back

=cut


#==============================
#==============================

=head2 Miscellaneous

=over 4

=cut


#------------------------------

=item quiet ONOFF

I<Class method.>
Suppress/unsuppress all warnings coming from this module.

    MIME::Lite->quiet(1);       ### I know what I'm doing

I recommend that you include that comment as well.  And while
you type it, say it out loud: if it doesn't feel right, then maybe
you should reconsider the whole line.  C<;-)>

=cut


sub quiet {
    my $class = shift;
    $QUIET = shift if @_;
    $QUIET;
}

=back

=cut


#============================================================


{package MIME::Lite::SMTP;

#============================================================
# This class just adds a print() method to Net::SMTP.
# Notice that we don't use/require it until it's needed!

use strict;
use vars qw( @ISA );
@ISA = qw(Net::SMTP);

# some of the below is borrowed from Data::Dumper
my %esc = ( "\a" => "\\a",
            "\b" => "\\b",
            "\t" => "\\t",
            "\n" => "\\n",
            "\f" => "\\f",
            "\r" => "\\r",
            "\e" => "\\e",
);

sub _hexify {
    local $_ = shift;
    my @split = m/(.{1,16})/gs;
    foreach my $split (@split) {
        ( my $txt = $split ) =~ s/([\a\b\t\n\f\r\e])/$esc{$1}/sg;
        $split =~ s/(.)/sprintf("%02X ",ord($1))/sge;
        print STDERR "M::L >>> $split : $txt\n";
    }
}

sub print {
    my $smtp = shift;
    $MIME::Lite::DEBUG and _hexify( join( "", @_ ) );
    $smtp->datasend(@_)
      or Carp::croak(   "Net::CMD (Net::SMTP) DATASEND command failed.\n"
                      . "Last server message was:"
                      . $smtp->message
                      . "This probably represents a problem with newline encoding " );
}


#============================================================

}
{package MIME::Lite::IO_Handle;

#============================================================

### Wrap a non-object filehandle inside a blessed, printable interface:
### Does nothing if the given $fh is already a blessed object.
sub wrap {
    my ( $class, $fh ) = @_;
    no strict 'refs';

    ### Get default, if necessary:
    $fh      or $fh = select;    ### no filehandle means selected one
    ref($fh) or $fh = \*$fh;     ### scalar becomes a globref

    ### Stop right away if already a printable object:
    return $fh if ( ref($fh) and ( ref($fh) ne 'GLOB' ) );

    ### Get and return a printable interface:
    bless \$fh, $class;          ### wrap it in a printable interface
}

### Print:
sub print {
    my $self = shift;
    print {$$self} @_;
}


#============================================================

}
{package MIME::Lite::IO_Scalar;

#============================================================

### Wrap a scalar inside a blessed, printable interface:
sub wrap {
    my ( $class, $scalarref ) = @_;
    defined($scalarref) or $scalarref = \"";
    bless $scalarref, $class;
}

### Print:
sub print {
    ${$_[0]} .= join( '', @_[1..$#_] );
    1;
}


#============================================================

}
{package MIME::Lite::IO_ScalarArray;

#============================================================

### Wrap an array inside a blessed, printable interface:
sub wrap {
    my ( $class, $arrayref ) = @_;
    defined($arrayref) or $arrayref = [];
    bless $arrayref, $class;
}

### Print:
sub print {
    my $self = shift;
    push @$self, @_;
    1;
}

1;
}
}
{package Email::Date::Format;

our $VERSION = '1.002';
our @EXPORT_OK = qw[email_date email_gmdate];

use Exporter;
BEGIN { our @ISA = 'Exporter' }
use Time::Local ();

=head1 NAME

Email::Date::Format - produce RFC 2822 date strings

=head1 SYNOPSIS

  use Email::Date::Format qw(email_date);
  
  my $header = email_date($date->epoch);
  
  Email::Simple->create(
    header => [
      Date => $header,
    ],
    body => '...',
  );

=head1 DESCRIPTION

This module provides a simple means for generating an RFC 2822 compliant
datetime string.  (In case you care, they're not RFC 822 dates, because they
use a four digit year, which is not allowed in RFC 822.)

=head2 FUNCTIONS

=over 4

=item email_date

  my $date = email_date; # now
  my $date = email_date( time - 60*60 ); # one hour ago

C<email_date> accepts an epoch value, such as the one returned by C<time>.
It returns a string representing the date and time of the input, as
specified in RFC 2822. If no input value is provided, the current value
of C<time> is used.

C<format_date> is exported only if requested.

=item email_gmdate

  my $date = email_gmdate;

C<email_gmdate> is identical to C<email_date>, but it will return a string
indicating the time in Greenwich Mean Time, rather than local time.

C<format_gmdate> is exported only if requested.

=cut

sub _tz_diff {
  my ($time) = @_;

  my $diff  =   Time::Local::timegm(localtime $time)
              - Time::Local::timegm(gmtime    $time);

  my $direc = $diff < 0 ? '-' : '+';
  $diff  = abs $diff;
  my $tz_hr = int( $diff / 3600 );
  my $tz_mi = int( $diff / 60 - $tz_hr * 60 );

  return ($direc, $tz_hr, $tz_mi);
}

sub _format_date {
  my ($local) = @_;

  sub {
    my ($time) = @_;
    $time = time unless defined $time;

    my ($sec, $min, $hour, $mday, $mon, $year, $wday)
      = $local ? (localtime $time) : (gmtime $time);

    my $day   = (qw[Sun Mon Tue Wed Thu Fri Sat])[$wday];
    my $month = (qw[Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec])[$mon];
    $year += 1900;

    my ($direc, $tz_hr, $tz_mi) = $local ? _tz_diff($time)
      : ('+', 0, 0);

    sprintf "%s, %d %s %d %02d:%02d:%02d %s%02d%02d",
            $day, $mday, $month, $year, $hour, $min, $sec, $direc, $tz_hr, $tz_mi;
  }
}

BEGIN {
  *email_date   = _format_date(1);
  *email_gmdate = _format_date(0);
};

1;


=back

=head1 PERL EMAIL PROJECT

This module is maintained by the Perl Email Project

L<http://emailproject.perl.org/wiki/Email::Date::Format>

=head1 AUTHOR

Ricardo SIGNES, <F<rjbs@cpan.org>>.

Adapted from Email::Date, by Casey West.

=head1 COPYRIGHT

Copyright (c) 2007, Ricarod SIGNES.  This module is free software; you can
redistribute it and/or modify it under the same terms as Perl itself.

=cut
}

import MIME::Lite;
import Email::Date::Format;

# my $script_full_name = $0;
# my $script_name = basename($script_full_name);
my $DB_USERNAME       = "system";
my $DB_USER_PASSWORD  = "a1d2m7i4";
my $DB_LOGICAL_NAME   = "mstore";
my $db_service = "mstore";
my $DB_SID = "mst1";
my $default_schedule = "0:0000:2359:1234567:10000:0";
my @schedule: shared;
my $current_stuid =0;
my $stuid_step = 100;
my @stuids;
my $retry_queue =Thread::Queue->new();
my $email_queue =Thread::Queue->new();
my $takeover_queue = Thread::Queue->new();
my $delete_queue = Thread::Queue->new();
my @retry_queues: shared;
my $update_queue = Thread::Queue->new();
my %processing_queue: shared;
my $log_queue = Thread::Queue->new();
my $success_count: shared = 0;
my $failed_count: shared = 0;
my $start_time: shared = time;
my $current_time: shared = time;
my %thread_next_id: shared;
my %thread_count: shared;
my %remaining: shared =0;
my @cleanup_dicom: shared;
my $loader_count: shared;
my %destination_source_db_uid: shared;
my @drive_list: shared;
my $exit: shared = 0;
my $free_space_pause: shared;
my $update_tk: shared;
my %processing_rate_limit: shared = (0=>20);
my $sample_sec = 120;
my $retry_queue_limit=2000;
my $log_queue_limit=200;
my @abbr: shared = qw(Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec);
my $imaginet_root:shared;
my $free_space_limit:shared  = 1; # GB	
my %logging_packages:shared;
my $fast_run_status:shared;
my $system_speed: shared = 1;
my %thread_list;

if (defined $ENV{'IMAGINET_ROOT'}){
	$imaginet_root = $ENV{'IMAGINET_ROOT'};
} else {
	$imaginet_root = "";
}
if ($imaginet_root eq "") {
  print "Environment variable IMAGINET_ROOT not defined\n";
}
my $schedule_rate:shared = 0;
my $start_email:shared = 0;
my $simulate: shared;
my %param: shared;
my %stats: shared;
my $db_setup_complete;
my %partial_stuids: shared;
my %loaders: shared;
my $clean_tables;
my %takeover_status: shared;
my %ae_watch: shared;
my %watch_data: shared;
my $watch_dog: shared;
my $watch_running;


my %defaults  = ( 
	'temp_dir' => 'multi_temp',
	'check_health'=> '1',
	'logging' => 0, 
	'log_file' => "Migrate_Studies_multi.log",
	'monitor_file' => "Migrate_Studies_multi_Monitor.log",
	'monitor_mode' => 'off',
	'sleep_interval' => '1',
	'clean_ir' => '1',
	'db_check_status' => '0',
	'status_initial'=> '2',
	'takeover_initial'=> '0',
	'takeover_final'=> '2',
	'takeover_failed'=> '3',
	'status_success'=> '99',
	'status_partial' => '4',
	'status_failed'=> '5',
	'status_pending' => '6',
	'status_running' => '7',
	'status_retry' => '8',
	'fast_status_initial'=> '0',
	'fast_status_success'=> '3',
	'fast_status_failed'=> '4',
	'fast_status_pending' => '1',
	'fast_status_running' => '2',		
	'log_mode'=> 'file',
	'query_level'=> 'STUDY',
	'query_model'=> 'STUDY_ROOT',
	'retry_interval'=> '300',
	'move_time_out' => '300',
	'continuous_mode' => '1',
	'min_drive_capacity' => '100',
	'free_space_check' => 0,
	'reset_didb_studies_failed_on_start' => 0,
	'limited_move_number' => 0,
	'email_to' => 'no.one@nothing.com',
	'email_from' => 'Proactive-Monitor@cs-notes.carestreamhealth.com',
	'email_cc' => 'no.one@nothing.com',
	'email_server' => '205.173.208.49',
	'email_send_time' => '070101',
	'email_enabled' => 0,
	'email_hour_interval' => 0,	
	'email_srsa' => '205.173.208.49',
	'email_outside' => 'cs-notes.carestreamhealth.com',	
	'server_name' => '',
	'delete_first' => '0',
	'debug_start' => '0000',
	'debug_end' => '0100',
	'debug_status' => 'disabled',
	'log_package' => 'all',
	'move_watch' => '0',
) ;



my %options_descriptions  = ( 
	'log_package' => 'Log Package (all)',
	'check_health'=> 'Check System Health 1/0',
	'temp_dir' => 'Temporary Folder',
	'clean_ir' => 'Delete IR Commands 1/0',
	'logging' => 'Log Level 0 -7', 
	'log_file' => "Log File Name",
	'monitor_file' => "Monitor File Name",
	'monitor_mode' => 'Monitor Mode (file/console/OFF)',
	'sleep_interval' => 'Sleep Interval sec',
	'db_check_status' => 'Check DB Status 1/0',
	'status_initial'=> 'Initial Status',
	'takeover_initial'=> 'Takeover Initial Status',
	'takeover_final'=> 'Takeover Final Status',
	'takeover_failed'=> 'Takeover Failed Status',
	'status_success'=> 'Final Status',
	'status_partial' => 'Partial Status',
	'status_failed'=> 'Failed Status',
	'status_pending' => 'Pending Status',
	'status_running' => 'Running Status',
	'status_retry' => 'Retry Status',	
	'fast_status_initial'=> 'Unhandled Status',
	'fast_status_success'=> 'Stored Status',
	'fast_status_failed'=> 'Failed Status',
	'fast_status_pending' => 'Pending Status',
	'fast_status_running' => 'Running Status',	
	'log_mode'=> 'Log Mode (file/console)',
	'query_level'=> 'Query Level',
	'query_model'=> 'Query Mode',
	'retry_interval'=> 'Retry Interval',
	'move_time_out' => 'Move Timeout in Sec',
	'continuous_mode' => 'Continuous Mode 1/0',
	'min_drive_capacity' => 'Minimum Drive Capacity',
	'free_space_check' => 'Free Space Check 1/0',
	'reset_didb_studies_failed_on_start' => 'Reset Failed Studies',
	'limited_move_number' => 'Limited Move Number',
	'email_to' => 'To: Email Address',
	'email_from' => 'From: Email Address',
	'email_cc' => 'CC: Email Address',
	'email_server' => 'SMTP Server IP',
	'email_send_time' => 'Status Send Time',
	'email_enabled' => 'Email Enabled',
	'email_hour_interval' => 'Email Interval',	
	'email_srsa' => 'SRSA Mail Server IP',
	'email_outside' => 'Out Side Email Address',	
	'admin_portal_ip' => 'Admin Portal IP',
	'registration_status' => 'Pending',
	'server_name' => 'Server Name',
	'debug_start' => 'Debug Start Time 24hr',
	'debug_end' => 'Debug End Time 24hr',
	'debug_status' => 'Debug enable 1 disabled 0',
	'delete_first' => 'Delete_first enable 1/ disable 0',
	'move_watch' => 'Watch enable 1 / disabled 0',
) ;
	
my @option_fields = ("option_key","option_value");

my @schedule_fields = (
	"source_id",
	"start_time",
	"end_time",
	"day_of_the_week",
	"rate",
	"processes",
	"type");

my %mig_default:shared = (
	'source_id' => 0,	
	'method' => 0, 
	'ae_destination' => "hereFIR",
	'ae_calling' => "callingAE",
	'ae_source' => "sourceAE",
	'source_ip' => "127.0.0.1",
	'source_port' => "2104",
	'custom_tag' => '',
	'description' => 'Migration 1',
	'processes' => 0,
	'debug' => 0,
	'rate' => 10000,
	'retry_limit'=> '3',
	'retry_partial'=> '3',
	'sort_order'=> 'asc',
	'speed'=>1,
	'custom_tag_sort'=>'',
	'check_for_partials'=>'0',
	'status'=>'Inactive'
);
my @takeovers;
my @takeover_fields = (	
	'row_id',
	'calling_ae',
	'called_ae',
	"to_char(start_date, 'YYYYMMDD')",
	"to_char(end_date, 'YYYYMMDD')",
	"to_char(cur_date, 'YYYYMMDD')",
	'custom_tag',
	'query_level',
	'query_model',
	'number_of_threads',
	'type',
	'spacing_time',
	'days_interval',
	'hour_period',
	'speed',
	'status',
	'dest_ae',
	'sort_order',
	'study_limit');
	
my @options_details= (
	"log_package:Watcher:Watcher",
	"log_package:Monitor:Monitor",
	"log_package:Send_Message:Send_Message",
	"log_package:Partials:Partials",
	"log_package:Scheduler:Scheduler",
	"log_package:LoadStuids:LoadStuids",
	"log_package:Takeover:Takeover",
	"log_package:Fast_Scheduler:Fast_Scheduler",
	"log_package:Fast_Check:Fast_Check",
	"log_package:Retry:Retry",
	"log_package:Move_Thread:Move_Thread",
	"log_package:LoadOptions:LoadOptions",
	"log_package:Update:Update",
	"log_package:SaveOptions:SaveOptions",
	"log_package:Post_Mig:Post_Mig",
	"log_package:Send_Mail:Send_Mail",
	"log_package:CleanIR:CleanIR",
	);

my %migration_jobs: shared;
my %takeover_jobs: shared;
my $takeover_update_queue = Thread::Queue->new();	

$migration_jobs{'0'} = \%mig_default;

$defaults{log_file} = cwd . "/$defaults{log_file}";
$defaults{monitor_file} = cwd . "/$defaults{monitor_file}";
$defaults{temp_dir} = cwd . "/$defaults{temp_dir}";

my %options: shared = %defaults;

my %status: shared = ( 
	'Initial' => $options{'status_initial'},
	'Success' => $options{'status_success'},
	'Failed' => $options{'status_failed'} ,
	'Running' => $options{'status_running'},
	'Pending' =>$options{'status_pending'},
	'Retry' => $options{'status_retry'},
	'Partial' => $options{'status_partial'}
);

sub Watcher {
	# this sub watches the watch list to see if there are dead puppy jobs Watched variables
		#  %ae_watch: 
		#  %watch_data: 
	my %watch_list; # keyd on study_instance_uid

	
	while (! $exit && $options{move_watch}){
		my $start_time = time;
		my $cur_time= time;
		while ($cur_time - $start_time < $options{move_time_out} ){
			sleep 1;
			$cur_time= time;
		}
		$log_queue->enqueue("7&Watcher:Looping: cur $cur_time start $start_time timeout $options{move_time_out} ");

		my $conn =  DBI->connect( "dbi:Oracle:${db_service}", $DB_USERNAME, $DB_USER_PASSWORD ) || sub {print "Can't Open Input Database On Local Host"};
		$conn ->{RaiseError} = 1;
		$conn ->{AutoCommit} = 1;
		$conn ->{ora_check_sql} = 0;
		$conn ->{RowCacheSize}  = 16;	


		#check watched jobs
		while( my( $study_instance_uid, $value ) = each %watch_data ){
			my $sel = "select count(*) from MEDISTORE.didb_raw_images r, MEDISTORE.didb_image_locations l, 	medistore.didb_sources s
				where l.raw_image_db_uid = r.raw_image_db_uid and l.source_db_uid = s.source_db_uid 
				and s.availability_type_db_uid is not null and study_instance_uid = '$study_instance_uid' ";
			$log_queue->enqueue("4&Watcher:Select: $sel");
			my $sth_count = $conn->prepare($sel);	
			my @res = $sth_count->fetchrow_array();
			
			my ($source_id, $ae, $start_time, $pid, $count, $last_run) = split (":", $value);
			
			$sth_count->exec();
			my @res = $sth_count->fetchrow_array();
			if (exists $watch_list{$study_instance_uid}){
				my ($watch_source_id, $watch_ae, $watch_start_time, $watch_pid, $watch_count, $watch_last_run) = split (":", $watch_list{$study_instance_uid});
				if (@res[0] <= $watch_count ){
					# We need to kill the pid and remove the values
					$log_queue->enqueue("4&Watcher:Killng:study_instance_uid $study_instance_uid, value: $value, pid $pid, initial: $watch_list{$study_instance_uid} current $res[0] ");
					# remove the thread value decrement thread count						
					kill -15, $pid;
					delete($watch_data{$study_instance_uid});
					delete($watch_list{$study_instance_uid});
				} 
				
			} 		
			$watch_list{$study_instance_uid} = "$source_id:$ae:$start_time:$pid:$res[0]".time;
			$log_queue->enqueue("7&Watcher:Checking:stuid $study_instance_uid, value: $watch_list{$study_instance_uid}");
		}
		# clean up orphaned watch items.
		foreach my $key (keys %watch_list){
			if (! exists $watch_data{$key}){
				delete($watch_list{$key});
			}
	
		}
		$conn->disconnect;
			
	}
	$watch_dog =0;
}

sub Monitor {
	my $conn;
	my $user_queue = Thread::Queue->new();
	my $db_version;
	my @body;
	my %events_level = (1=> "Info", 2=>"Warn", 3=>"Slow down", 4=>"Stop");
	my @error;
	my $free_limit = 20;
	my $sleep_time = 300;
	my %email_info = ( 'Reason' => 'none',
		'Operator' => 'none',
		);

	my %drive_table;
	
	&Monitor_Main;
	
	sub Monitor_Main {
		my $count=1;
		&Open_DB_Monitor;
		Post_Event(('ACK_MST','Monitor Start Up','System'));
		while (! $exit){
			if ( $options{check_health} eq "1"){
				@body = [];
				&Update_Drive_Table;
				&Check_Tablespace;
				&CPU_Load;
				&Check_Queues;
				&Check_MVSMAIN;
				&Check_Error;
				&Mig_Status;

				my $s = &Print_Body;
				# $log_queue->enqueue("7&Print_Body: $s");
				# if ($count == 3 ){$exit++;} # remove for production and fix sleep time to 300 (5 min)
				sleep 1;
				$count++;
				if (scalar @error){&Send_Message}
				if (&Post_User_Event) {&Send_Message};
			}
			sleep 120; # sleep 2 minutes between runs
		}
		Post_Event(('ACK_MSP','Monitor Shut Down','System'));
		$conn->disconnect();
	}

	sub Send_Message {
		my $message_text = join('\n',@body);
		my @res = Get("select SOURCE_ID,
		DESCRIPTION, STATUS_CODE
		from medistore.usc_mig_migrations");

		my $status = $events_level{@res[2]};		
		my $subject = "Data Migration Error at @res[1] The Migration is now $status";
		$email_queue->enqueue("Monitor:Send_Message|$subject|$message_text");

		Post_Event(('ACK_EMA', "To: $options{'email_to'}, From: $options{'email_from'}, Subject: $subject, $message_text"));
		# print "Sending Mail\n";
	}
	
	sub Post_Event {
		# error format - error Code, Description, sub Codes with ACK_ infront will be acknowleged 
		my @event = @_;
		my $sel = "Select count(*) from medistore.USC_MIG_EVENTS 
		where EVENT_ACK_TIME is null and EVENT_CODE = '@event[0]' 
		and EVENT_SUB_CODE = '@event[2]'";
		my @res = Get($sel);
		my $event_code = @event[0];
		my $ack_date = "null";
		my $ack_user = "null";
		my $id = @event[3];
		if (! $id){$id = 0};
		if ($event_code =~ m/ACK_/){
			$event_code = substr($event_code,4);
			$ack_date = "sysdate";
			$ack_user = "'Monitor'";
			if ($event_code ne 'EMA'){$id =0;}
		}
		# Only insert new events.  They are not acknowleged.
		if (! @res[0]){
			my $sel = "insert into medistore.USC_MIG_EVENTS 
			(ROW_ID, EVENT_TIME, EVENT_CODE, EVENT_SUB_CODE,
			EVENT_ACK_TIME, EVENT_ACK_USER, SOURCE_ID, EVENT_DATA, SERVER_NAME) values 
			(MEDISTORE.USC_MIG_EVN_ROW.nextval, sysdate, '$event_code', '@event[2]', $ack_date, $ack_user, $id, ?, '$options{server_name}')";
			my $sth = $conn-> prepare ($sel);
			$sth->bind_param(1, @event[1]);
			$sth->execute();
		}
	}

	sub Post_User_Event {
		# error Code, Description, sub Codes
		my $e_count;
		while ($user_queue->pending()){
			my $msg = $user_queue->dequeue();
			my @event = split('|', $msg);
			Post_Event(@event);
			$e_count++;
		}
		return $e_count;
	}
	
	sub Mig_Status {
		if (! $options{check_health}) {$system_speed=1} 
		else {
			my $sel = "Select nvl(max(EVENT_SEVERITY), 1) from medistore.usc_mig_events v, medistore.usc_mig_events_details d
				where d.EVENT_CODE = v.EVENT_CODE and EVENT_ACK_TIME is null and nvl(ignore, 0)= 0";
			my %code_map = (3=>.5, 4=> 0, 2=> 1, 1=> 1);
			my @res = Get($sel);
			my $speed = $code_map{@res[0]};
			$log_queue->enqueue ("6&Mig_Status: set speed $speed");
			if ($speed != $system_speed){
				if ($system_speed == 0 ){
					my $cmd = 'taskkill /IM take_over.exe /F';
					`$cmd`;
				}
				$system_speed = $speed;
				$log_queue->enqueue("1&Monitor:Speed Change: $speed");
			};
		};
	}
	
	sub Check_MVSMAIN {
		my $cmd = "AdminCommand.exe status";
		my $res = `$cmd`;
		my @data;
		my @pools = split('\n',$res);
		my @header = ("Service","Max Services", "Pooled Services", "Raised Services", "Idle Services", "Active Services", "Pending Requests", "Total Requests");
		push @data, \@header;
		foreach my $pool (@pools){
			my @parts = split(', ',$pool);
			my $front = @parts[0];
			unshift @parts, @parts[0];
			@parts[0] =~ s/:.*//;
			@parts[0] =~ s/[(|)]//g;
			@parts[1] =~ s/.*\): //;
			for (my $i=1; $i < @parts; $i++){
				@parts[$i] =~ s/.*: //;
			}
			if (@parts[6] > 0){ my @line = ('POL',"MVSMAIN Service Pending is at @parts[6]", @parts[0]);  push @error, \@line}
			push @data, \@parts;
		}
		push @body, "<h2>MVSMAIN</h2>";
		push @body, Format_Data(@data);
	}

	sub Check_Error {
		# medistore.usc_mig_events
		my $sth = $conn->prepare("select event_code||'|'|| event_sub_code from medistore.usc_mig_events where EVENT_ACK_TIME is null and EVENT_CODE not in ('SLO','STP')");
		my %events;
		$sth->execute();
		while (my @res = $sth->fetchrow_array()){
			$events{@res[0]} = 1; 
		}		
		
		if (scalar @error > 1){
			my @data;
			push @body, "<h2>Errors</h2>";
			my @header = ( "Error Code", "Description");
			push @data, \@header;
			foreach my $line (@error){
				&Post_Event(@{ $line });
				push @data, $line;
				my ($one, $two, $three) = @{ $line };
				$events{$one.'|'.$three} = 0;
			}
			my $text = Format_Data(@data);
			$log_queue->enqueue("3&Monitor:Error Detected: $text");
			push @body, $text;
			Send_Message;
		}
		foreach my $evt_sub (keys %events){
			if ($events{$evt_sub} == 1){
				Run("Update medistore.usc_mig_events set EVENT_ACK_TIME = sysdate, EVENT_ACK_USER = 'Monitor' where event_code||'|'|| event_sub_code = '$evt_sub'");
			}		
		}
		@error = ();	
	}	
		
	sub Check_Queues {
		# check inforouter whole study arrived queue
		# medistore.ar_utag_queue_table
		# scheck RIS sync queue
		# Check HL7 inbound queue
		# check dicom connections
		# check inforoutor pending 
		# events need id, time, type, level (1 info, 2 warn, 3 slow down, 4 stop), status, description
		my @data;
		my @queues = ("medilink.mdb_mst_queue_table", 
		"medilink.mdb_pix_queue_table", "medilink.mdb_message_queue_table", 
		"medilink.mdb_report_queue_table", "medilink.mdb_sync_queue_table",
		"medistore.ar_ris_sync_queue_table", "medistore.ar_utag_queue_table",
		"medistore.ar_image_queue_table");
		
		my @ar_queues = ( "autorouter.ar_copy_queue_table", "autorouter.ar_generic_queue_table",
		"autorouter.ar_int_copy_queue_table", "autorouter.ar_message_queue_table",
		"autorouter.ar_dist_queue_table", "autorouter.ar_dupstudy_queue_table");
		#  This one is not used but included for reference
		
		my %table_limit = ("autorouter.commands_data"=> 150000);
		# when queues are full we can slow down but don't need to stop
		my @header = ("Queue Name", "Value");
		push @data, \@header;
		foreach my $queue (@queues){
			my $queue_name = substr($queue, 11);
			my $sel = "select count(*) from $queue";
			my @res = $conn->selectrow_array($sel);
			if (@res[0] > 500){ my @line = ('QUE',"Error Queue $queue is at @res[0]", $queue_name);  push @error, \@line}
			my @q_data = ($queue, @res[0]);
			push @data, \@q_data;
		}
		push @body, "<h2>Queues</h2>";
		push @body, Format_Data(@data);

		my @table_data;	
		my @header = ("Table Name", "Count");
		push @table_data, \@header;

		#when the tables are full stop
		foreach my $queue (keys %table_limit){
			my $sel = "select count(*) from $queue";
			my @res = $conn->selectrow_array($sel);
			if (@res[0] > $table_limit{$queue}){ my @line = ('AJB',"Error Queue $queue is at @res[0]", 'commands_data');  push @error, \@line}
			my @q_data = ($queue, @res[0]);
			push @table_data, \@q_data;
		}
		push @body, "<h2>Inforouter Job Counts</h2>";
		push @body, Format_Data(@table_data);	
	}

	sub CPU_Load {
		my $cmd = "wmic cpu get loadpercentage";
		my $response = `$cmd`;
		my @load = split('\r\n',$response);
		my $tl =0;
		my $count=0;
		my @data;
		my @header = ("CPU","Load");
		push @data, \@header;
		foreach my $ld (@load){
			# chomp ($ld);
			$ld =~ s/\s+$//;
			if ($ld =~ m/Load/){next}
			$count++;
			$tl += $ld;
			my @line = ($count, $ld);
			push @data, \@line;
			
		}
		my $total = int($tl / $count);
		if ($total > 80) {my @line = ('CPU',"CPU Load $total",'CPU'); push @error , \@line}
		push @body, "<h2>CPU Load</h2>";
		my @line = ("Total", $total);
		push @data, \@line;
		push @body, Format_Data(@data);
	}

	sub Update_Drive_Table{
		my @data;
		my $letter = shift;
		my $space_command = "wmic logicaldisk get size,freespace,caption";
		$log_queue->enqueue("6&$space_command");
		my $space;
		$space = `$space_command`;
		my @info = split(/\r/,$space);
		my @header = ("Drive","Free","Total","% Free");
		push @data, \@header;	
		foreach my $row (@info){
			if ($row =~ m/Free/){next};
			chomp $row; 
			$row=~ s/\r|\n+//g;
			my ($letter, $free, $total) = split(/\s+/, $row);
			if (! $letter || $letter eq "Caption"){next};
			my $percent;
			if ($total eq "" || $total == 0) {
				$percent = 0;
			} else {
				$percent = int($free/$total*100);
			}
			if (! defined $free){$free =0}
			$free = int ($free / (1024 * 1024 * 1024));
			$total = int ($total / (1024 * 1024 * 1024));
			if ($total eq "Size"){next;}
			$drive_table{$letter} = $free;
			# print "$letter\t$free GB\t\t$total GB\t\t$percent%\n";
			my @line = ($letter, $free, $total, $percent);
			push @data, \@line;
			if ($free < $free_limit && $percent > 0) {
				my @l = ('DRV', "Drive Full Error: $letter, $free GB, $total GB, $percent%", $letter);
				push @error , \@l 
			}
			$log_queue->enqueue("6&Update_Drive_Table: $letter, $free GB, $total GB, $percent%");
		}
		push @body, "<h2>Drives</h2>";
		push @body, Format_Data(@data);
	}	

	sub Check_Tablespace {
		my @data;
		my $sel = "select df.tablespace_name, --Tablespace
		totalusedspace , --Used MB
		(df.totalspace - tu.totalusedspace), --Free
		df.totalspace, -- total
		round(100 * ( (df.totalspace - tu.totalusedspace)/ df.totalspace)) --% Free
		from
		(select tablespace_name,
		round(sum(bytes) / 1048576) TotalSpace
		from dba_data_files
		group by tablespace_name) df,
		(select round(sum(bytes)/(1024*1024)) totalusedspace, tablespace_name
		from dba_segments
		group by tablespace_name) tu
		where df.tablespace_name = tu.tablespace_name";
		my $sth = $conn->prepare($sel);
		$sth->execute();
		my @header = ("Tablespace","Used","Free","Total","% Free");
		push @data, \@header;
		while(my @result= $sth->fetchrow_array()){
			if ($result[4] < 12) {my @line = ('TBL', "Table Space $result[0], $result[4]", $result[0]); push @error , \@line}
			push @data, \@result;
		}
		push @body, "<h2>Tablespaces</h2>";
		push @body, Format_Data(@data);
	}

	sub Format_Data {

		my @data = @_;
		my $line = @data[0];
		my $col_width = 8;
		# my $length = scalar $$line;
		my @max_col;
		my $table = "<table style=\"width:100%\">\n";

		foreach my $line (@data){
			my $col_num;
			foreach my $col (@{ $line }){
				my $max = int (length($col) / $col_width );
				if ($max_col[$col_num] < $max){
					@max_col[$col_num] = $max;
				}
				$col_num++;
			}
			
		}
		my $line_count;
		foreach my $line (@data){
			$table .="<tr>";
			my $col_num;
			foreach my $col (@{ $line }){
				if (! $line_count) {$table .="<th>"} 
				else {$table .="<td>";}
				$table .="$col";
				$col_num++;
				if (! $line_count) {$table .="</th>"} 
				else {$table .="</td>";}
				
			}
			$table .="</tr>\n";
			$line_count++;
		}
		$table .="</table>\n";
		return $table;
	}

	sub Print_Body {
		my $s = "<html><head>
	<style>
	table {
	  font-family: arial, sans-serif;
	  border-collapse: collapse;
	  width: 100%;
	}
	td, th {
	  border: 1px solid #dddddd;
	  text-align: left;
	  padding: 8px;
	}
	tr:nth-child(even) {
	  background-color: #dddddd;
	}
	</style>
	</head><body>\n";
		foreach my $line (@body){
			$s .= $line;
		}
		$s .= "</body></html>";
		return $s;
	}

	sub Open_DB_Monitor{
		$log_queue->enqueue("3&Open_DB Monitor: Starting"); 
		$conn =  DBI->connect( "dbi:Oracle:${db_service}", $DB_USERNAME, $DB_USER_PASSWORD ) || sub {print "Can't Open Input Database On Local Host"};
		$conn ->{RaiseError} = 1;
		$conn ->{AutoCommit} = 1;
		$conn ->{ora_check_sql} = 0;
		$conn ->{RowCacheSize}  = 1;
		$log_queue->enqueue("3&Open_DB: Ending");
		my $version = $conn->func('ora_server_version');
		$db_version =  @$version[0];
		
		sub Run{
			my $sel = shift;
			$log_queue->enqueue("3&Monitor: Run: $sel");
			my $res = $conn->do($sel);
		}
		
		sub Get{
			my $sel = shift;
			$log_queue->enqueue("3&Get: $sel");
			my @res = $conn->selectrow_array($sel);
			return @res;
		}
	}
}

sub Partials{
	#This if for processing retries on partials
	my $sec_count =0;
	sleep 30;
	while (! $exit){
		sleep 1;
		$sec_count++;
		my @stuid_list;
		my @failed_list;
		if ($sec_count >= 300){
			$sec_count = 0;
			my $conn =  DBI->connect( "dbi:Oracle:${db_service}", $DB_USERNAME, $DB_USER_PASSWORD ) || sub {print "Can't Open Input Database On Local Host"};
			$conn ->{RaiseError} = 1;
			$conn ->{AutoCommit} = 1;
			$conn ->{ora_check_sql} = 0;
			$conn ->{RowCacheSize}  = 16;
			my $sel = "select s.study_instance_uid, source_id from medistore.didb_studies_import i,
			medistore.didb_studies s
			where 
			s.study_instance_uid = i.study_instance_uid and 
			s.number_of_study_images < i.number_of_study_images and
			i.study_status = '$options{status_success}' and rownum < 200";
			$log_queue->enqueue("7&Partials: $sel");
			
			my $fsel = "update medistore.didb_studies_import set study_status = ? 
			where study_instance_uid = ? and source_id = ?  ";
			$log_queue->enqueue("7&Partials: $fsel");
			my $sth = $conn->prepare($sel);
			$sth->execute();
			my $fail = $conn->prepare($fsel);
			
			while(my @res =$sth->fetchrow_array()){
				next if ! defined $migration_jobs{$res[1]};
				$partial_stuids{$res[0]}++;
				my $new_status;
				if ($partial_stuids{$res[0]} > $migration_jobs{$res[1]}{retry_partial}){
					$new_status = $options{status_failed};
					delete $partial_stuids{$res[0]};
				} else {
					$new_status = $options{status_initial};
				}
				$fail->bind_param(3, $res[1]);
				$fail->bind_param(2, $res[0]);
				$fail->bind_param(1, $new_status);
				$log_queue->enqueue("7&Partials: $res[0]");
				$fail->execute();
			}
			$conn->disconnect;
		}
		
	}
}

sub Scheduler{
	my ($sec,$min,$hour,$mday,$mon,$year,$wday,$yday,$isdst) = localtime(time); 
	$log_queue->enqueue("2&Scheduler:Starting");
	$wday++;
	my $ft = sprintf("%02d", $hour).sprintf("%02d", $min);
	my $dirty = 0;
	my %update;
	my $applying;
	foreach my $value (@schedule){
		my ($source_id, $start, $finish, $days, $rate, $processes) = split(':',$value); 
		my $idx = index $days, $wday;
		if ($idx >= 0){
			if ($ft >= $start && $ft <= $finish){
				if ($processes >0 ){
					$migration_jobs{$source_id}{processes_current} = $processes;
				}
				if ( $processing_rate_limit{$source_id} ne $rate){
					$processing_rate_limit{$source_id} = $rate;
					my $conn =  DBI->connect( "dbi:Oracle:${db_service}", $DB_USERNAME, $DB_USER_PASSWORD ) || sub {print "Can't Open Input Database On Local Host"};
					$conn ->{RaiseError} = 1;
					$conn ->{AutoCommit} = 1;
					$conn ->{ora_check_sql} = 0;
					$conn ->{RowCacheSize}  = 16;
					foreach my $s_id (keys %update){
						my $sel = "update medistore.usc_mig_migrations set rate = $rate where source_id = $source_id";
						$conn->do($sel);
					}
					$conn->disconnect();
				}
				$log_queue->enqueue ("7&Scheduler:Applying: migration rate $rate, new_limit $processing_rate_limit{$source_id}, source_id $source_id, $processes ");	
			}
		}
		
	}
}

sub LoadStuids(){
	# Open stuid source file if Available


	my ($source_id) = @_;
	$loaders{$source_id}='Active';
	$log_queue->enqueue ("1&LoadStuids: Starting: $source_id, Tag $migration_jobs{$source_id}{custom_tag}, Order $migration_jobs{$source_id}{sort_order} , Tag Sort $migration_jobs{$source_id}{custom_tag_sort}");		
	my $loader_count++;

 
	my $conn =  DBI->connect( "dbi:Oracle:${db_service}", $DB_USERNAME, $DB_USER_PASSWORD ) || die  "Can't Open Input Database On Local Host";
	$conn ->{RaiseError} = 1;
	$conn ->{AutoCommit} = 1;
	$conn ->{ora_check_sql} = 0;
	$conn ->{RowCacheSize}  = 16;	
	
	my $sel;
 

	#Load Using the DB
	if ($options{reset_didb_studies_failed_on_start}){
		$sel = "update medistore.didb_studies_import set study_status = $options{status_initial}
		where source_id = $source_id and study_status in ($options{status_retry}, $options{status_pending}, $options{status_running})";
	} else {
		$sel = "update medistore.didb_studies_import set study_status = $options{status_initial}
		where source_id = $source_id and study_status in ( $options{status_pending}, $options{status_running})";
	};
	$conn->do($sel);
	# my $sel = "select study_instance_uid  from medistore.didb_studies_import 
	# where study_status = $options{status_initial}  $s_id
	# order by sort_field $migration_jobs{$source_id}{sort_order} FETCH FIRST $processing_rate_limit{$source_id} ROWS ONLY";

	my $sth_update = $conn->prepare("update medistore.didb_studies_import set study_status = ?, time_started = sysdate, time_ended = sysdate where study_instance_uid =? and source_id = ?");	
	my $total_count = 0;
	my $to_do = 1;
	my $study_counter;
	my $tick_counter=1;	
	my $last_rate;
	my $elapsed = 0 ;
	my $tag_filter;
	my %job;
	OUTER: while (  $options{continuous_mode}) {
		$log_queue->enqueue ("7&LoadStuids:$source_id:Execute:Running Outer");
		my @stuids;
		sleep 1;
		{	
			lock (%migration_jobs);
			%job = %{ $migration_jobs{$source_id} };
		}
		my $last_time = time;		
		while ( $job{status} eq "Active") {
			{	
				lock (%migration_jobs);
				%job = %{ $migration_jobs{$source_id} };
			}		

			my $current_rate = $job{speed} * $processing_rate_limit{$source_id};
			my $studies_per_sec  = $current_rate / 3600;
			$elapsed =  time - $last_time ;	
			if ($elapsed > 3600 || $last_rate != $current_rate){
				$study_counter = 0;
				$last_time = time;
				$elapsed =0;
				$tick_counter = 0;
				$last_rate = $current_rate;
			}
			$tick_counter++;

			
			
			INNER: while ($study_counter < $elapsed * $studies_per_sec){
				
				{	
					lock (%migration_jobs);
					%job = %{ $migration_jobs{$source_id} };
				}
				$current_rate = $job{speed} * $processing_rate_limit{$source_id};
				$studies_per_sec  = $current_rate / 3600;		
				if ($options{limited_move_number}){
					$total_count++;
					if ( $options{limited_move_number} < $total_count){
						$log_queue->enqueue ("6&LoadStuids:$source_id:MoveLimitReached:$options{limited_move_number}");
						last OUTER;
					}
				}
				if ($job{status} eq "Inactive"){
					$log_queue->enqueue ("6&LoadStuids:$source_id:InActiveStop");
					last OUTER;
				}	
				while ($free_space_pause){
					$log_queue->enqueue ("6&LoadStuids:$source_id:FreeSpace Pausing 10 sec");
					sleep 10;
					$last_time = time;
					$study_counter = 0;
				}
				while (! $studies_per_sec ){
					sleep 1; 
					$current_rate = $job{speed} * $processing_rate_limit{$source_id};
					$studies_per_sec  = $current_rate / 3600;	
					$last_time = time;
					$study_counter = 0;
					$log_queue->enqueue ("7&LoadStuids:$source_id:Sleeping on Studies Per Sec = 0");
				}
			
				
				if (! scalar @stuids){
					
					my $fetch_limit = int($job{processes_current} + $studies_per_sec);	
					$log_queue->enqueue ("6&LoadStuids:$source_id:Execute:Status, $options{status_initial}, Source_id $source_id, Threads: $job{processes_current}, Fetch Limit: $fetch_limit");

					my $custom_tag = $job{custom_tag};
					my $sort_order = $job{sort_order}; 
					my $custom_tag_sort = $job{custom_tag_sort};
					
					if (lc $sort_order ne 'asc') {$sort_order = 'desc'} 
					$tag_filter;
					if ($custom_tag){ $tag_filter = " and custom_tag = '$custom_tag'"};
					my $sort_phrase = "sort_field $sort_order";
					if ($custom_tag_sort ne 'none'){$sort_phrase = "custom_tag $sort_order, $sort_phrase "}
					
					$sel = "select * from (select i.study_instance_uid, i.study_status, nvl(study_db_uid, 0) study_db_uid from medistore.didb_studies_import i,
						medistore.didb_studies s
						where i.study_instance_uid = s.study_instance_uid(+) and 
						i.study_status = $options{status_initial} and source_id = $source_id $tag_filter order by $sort_phrase ) where rownum <= $fetch_limit";	
					
					$log_queue->enqueue ("6&LoadStuids:Statement:$sel");
					 
					my $sth = $conn->prepare($sel);
					$sth->execute();
					
					while (my @results= $sth->fetchrow_array()){
						push @stuids, $results[0].":".$results[2];
						$log_queue->enqueue ("6&LoadStuids:$source_id:Adding to Buffer $results[0]: Current Status, $results[1], New Status, $options{status_pending}, Source ID, $source_id");
						$sth_update->execute( $options{status_pending}, $results[0], $source_id);
					}
					
					if (! scalar @stuids){$last_time = time; $study_counter = 0; last INNER};
				}		
				my $stuid = shift @stuids;
				if (! $stuid) {next;}
				while ($processing_queue{$source_id}->pending() > 1+int($studies_per_sec)){
					$log_queue->enqueue ("7&LoadStuids:$source_id:Sleeping on Queue Full");
					sleep 1;
				}		
				$study_counter++;

				$log_queue->enqueue ("6&LoadStuids:Queuing Message, $stuid,time /round: ".time.", /last_time: $last_time /elapsed: $elapsed, count: $study_counter sourceId: $source_id");
				$processing_queue{$source_id}->enqueue("$stuid:".time.":0:0:$source_id");
			}
			$sel = "select count(*) from medistore.didb_studies_import where study_status = $options{status_initial} $tag_filter and source_id = $source_id";
			my @result = $conn->selectrow_array($sel);
			# keep going until none remain
			$remaining{$source_id} = $result[0];
			my $should_be = $elapsed * $studies_per_sec;
			if ($tick_counter % 10 == 0){
				$log_queue->enqueue ("7&LoadStuids:EndRun: $source_id Remaining $result[0], Scnt: $study_counter, ShouldBe: $should_be Rate: $current_rate");
			}
			sleep 1;
		};	
	};
	
	$conn->disconnect;
	while ($processing_queue{$source_id}->pending()) {
		sleep 1;
	};
	
	$log_queue->enqueue ("6&LoadStuids:Source: $source_id: Loader Exiting");
	push @cleanup_dicom, $source_id;
	$loaders{$source_id}='complete';
	$loader_count--;	

}

sub MainLoop(){
	&Startup;
	my $current_status;
	my $last_event_time;
	my $clean_count = 1;

	while(! $exit){

		if ($options{move_watch} && ! $watch_dog){
			$thread_list{watcher} = threads->create('Watcher')->detach();
			$watch_dog++;
		}
		if ($clean_count % 2 == 0){
			&LoadOptions;
			# print Dumper(\%migration_jobs); 
			&LoaderThreadCheck;
			&Scheduler;
			&Takeover_Start;
			&ThreadChecker;
			while (@cleanup_dicom){
				my $source_id = shift (@cleanup_dicom);
				$thread_list{CleanDicom}=threads->create('CleanDicom',$source_id)->detach();
			}

					
			
		}
		if ($clean_count % 30 == 0){
			if ($options{db_check_status}){
				&DB_Status_Check;
			}
			if ($options{clean_ir}){
				&CleanIR;
			}
		}
		sleep 10;
		$clean_count++;

	}
	&CleanUp;
	
	sub CleanDicom {
		# Gracefull clean up
		my $source_id = shift;
		while ($retry_queue->pending() || $processing_queue{$source_id}->pending()){
			sleep 1;
		}	
		for (my $i=0; $i< $thread_count{$source_id}; $i++){
			$processing_queue{$source_id}->enqueue("exit:0:0:0:0:0:CleanDicom");
		}
	}	
	
	sub LoaderThreadCheck{
		# starts new tasks for loades and move threads
		foreach my $source_id (keys %migration_jobs){
			my $source_id = $migration_jobs{$source_id}{source_id};
			if (! exists $loaders{$source_id} || $loaders{$source_id} eq ''){
				$loaders{$source_id} = "new";
			}				
			if (! exists $loaders{$source_id}){
				$loaders{$source_id} = "new";
			}		
			if ($loaders{$source_id} eq 'complete' && $migration_jobs{$source_id}{status} eq "Active"){
				$loaders{$source_id} = 'new';
			}
			if ($loaders{$source_id} eq 'new' && $migration_jobs{$source_id}{status} eq "Active"){
				$processing_queue{$source_id} = Thread::Queue->new();
				threads-> create('LoadStuids', 
					$source_id
				)->detach();			
			}			
			my $processes = $migration_jobs{$source_id}{processes_current};
			my $diff = $thread_count{$source_id}-$processes;
			$log_queue->enqueue("7&LoaderThreadCheck:Checking:Source ID - $source_id Loader - $loaders{$source_id} Processes - $processes Mig_Status - $migration_jobs{$source_id}{status} ");
			if ($diff > 0){
				if ($migration_jobs{$source_id}{status} eq "Active"){
					&EndThread($source_id, $diff);
				} else {
					&EndThread($source_id, $thread_count{$source_id});
				}
			} elsif ($diff <0){
				$diff = abs($diff);
				if ($migration_jobs{$source_id}{status} eq "Active"){
					&StartThread($source_id, $diff);
				}
			}

		}
	}
}
     
sub Statistics{
	my @five_queue;
	my @hour_queue;
	my @daily_queue;
	my $start_time = time;
	push(@five_queue, 0);
	push(@hour_queue, 0);
	push(@daily_queue,0);
	my $queue_int = 60;
	my $count=0;
	my $hourly_count = 0;
	my $daily_vol = 0;
	my $header_count =0;
	
	while(! $exit){
		sleep 5;
		my $stat_count = $success_count+$failed_count;
		my $now = time;
		$hourly_count++;
		push(@five_queue, $stat_count );
		push(@hour_queue, $stat_count);
		if (scalar @five_queue >5){shift @five_queue};
		if (scalar @hour_queue >60){ shift @hour_queue;};
		if (scalar @daily_queue >24){ shift @daily_queue;};
		if ($hourly_count >= 60){
			push(@daily_queue, $stat_count);
			$hourly_count = 0;
			$daily_vol = $daily_queue[$#daily_queue] - $daily_queue[0];
		}
		my $five_rate;
		my $hour_rate;
		if (scalar(@five_queue) < 2){$five_rate = 0} else {
			$five_rate = int(($stat_count-$five_queue[0]) /  (scalar (@five_queue )-1) * 3600 / $queue_int   );
		}
		if (scalar(@hour_queue) < 2){$hour_rate = 0} else {
			$hour_rate = int(($stat_count-$hour_queue[0])  / (scalar (@hour_queue )-1) * 3600 / $queue_int   );
		}
		my $total_rate = int ($stat_count *3600/($now - $start_time));
		my $ttc = 0;
		my $pend = 0;
		my $remain_total;
		foreach my $source_id (keys %migration_jobs){
			$ttc =+ $thread_count{$source_id};
			if (exists $processing_queue{$source_id}){
				$pend =+ $processing_queue{$source_id}->pending();
				$remain_total =+ $remaining{$source_id};
			}
		}   
		my $to_go = $remain_total + $pend+$retry_queue->pending();
		my $eta_hr = $to_go / ($hour_rate+.01);
		my $eta =  sprintf ("%.2f",  $eta_hr);
		my $fr = sprintf("%5s", $five_rate);
		my $hr = sprintf("%5s", $hour_rate);
		my $tr = sprintf("%6s", $total_rate);
		my $dv = sprintf("%6s", $daily_vol);
		my $stc = sprintf("%7s", $stat_count);
		my $sc = sprintf("%7s", $success_count);
		my $fc = sprintf("%7s", $failed_count);

		my $tg= sprintf("%8s", $to_go);

		my $tc = sprintf("%6s", $ttc);
		$count ++;
		my $data_format = Format_Stats('stats:'.time.": $fr $hr $tr $dv $stc $sc $fc  $tc $tg $eta");
		my $hdr_format = Format_Stats('stats:'.time.": 5 Min    Hr    Ave   24hr    Done    Pass    Fail Threads    To go ETA hrs");
		my $email_body = "<body>
			<h1>Migration Report</h1>
			<table border=\"1\">
				<tr>
					<th>5 Min</th>
					<th>Hr</th>
					<th>Ave</th>
					<th>24 Hr</th>
					<th>Done</th>
					<th>Pass</th>
					<th>Fail</th>
					<th>Threads</th>
					<th>To go</th>
					<th>ETA Hrs</th>
				</tr>
				<tr>
					<td>$five_rate</td>
					<td>$hour_rate</td>
					<td>$total_rate</td>
					<td>$daily_vol</td>
					<td>$stat_count</td>
					<td>$success_count</td>
					<td>$failed_count</td>
					<td>$ttc</td>
					<td>$to_go</td>
					<td>$eta_hr</td>
				</tr>
			</table>
		</body>";
		
		
		Email_Stats( $queue_int, $email_body);
		
		if ($count % 2 == 0){
			$count = 0;
			
			if ($header_count % 5 == 0){
				&Print_Monitor($hdr_format);
			}
			$header_count++;
			&Print_Monitor($data_format);
		}
		sleep $queue_int -5;
	}
	
	sub Email_Stats{
		my ( $time_int, $body) = @_;
		if (! $options{email_enabled}){return};
		my ($sec,$min,$hour,$mday,$mon,$year,$wday,$yday,$isdst) = localtime(time);
		$year += 1900;
		$mday = sprintf("%02d", $mday);
		# $hour = sprintf("%02d", $hour);
		$min = sprintf("%02d", $min);
		$sec = sprintf("%02d", $sec);
		my $time_now = "$hour$min$sec";
		my $sec_next = substr($options{email_send_time},-2)+$time_int % 60;		
		
		my $min_next = substr($options{email_send_time},2,2)+int ($time_int/60);
		$min_next = sprintf("%02d", $min_next);
		$sec_next = sprintf("%02d", $sec_next);
		my $hour_next = substr($options{email_send_time},0,2)+ int ($time_int / 3600);
		# $hour_next = sprintf("%02d", $hour_next);
		my $time_send = int($options{email_send_time});
		
		if (! $start_email){
			$start_email =1;
			&Send_Mail($body);
		}
		my $window = int ($time_int / 3600);
		my @times;
		if (! $options{email_hour_interval}){
			push @times, $options{email_send_time}
		} else {
			for (my $i = $time_send % $options{email_hour_interval}; $i< 25; $i+= $options{email_hour_interval}){
				my $check_time = sprintf("%02d", $i).substr($options{email_send_time},-4);
				push @times, $check_time;
			}
		} 
		foreach my $t (@times){
			my $delta = $t - $time_now;
			if ($delta >=0 && $delta < $window ){
				$log_queue->enqueue("8&Statistics:Email_Stats:  $t Now: $time_now Delta: $delta Window: $window Enabled $options{email_enabled}");
				&Send_Mail($body);			
			} else {
				$log_queue->enqueue("8&Statistics:Email_Stats: Time Not Ready Check: $t Now: $time_now Delta: $delta Window: $window Enabled $options{email_enabled}");
			}	
		}

	}
	
	sub Format_Stats{
		my $item = shift;
		my ($status, $event_time, $message) = split(':',$item);
		my ($sec,$min,$hour,$mday,$mon,$year,$wday,$yday,$isdst) = localtime($event_time);
		$year += 1900;
		$mday = sprintf("%02d", $mday);
		$hour = sprintf("%02d", $hour);
		$min = sprintf("%02d", $min);
		$sec = sprintf("%02d", $sec);
		my $date = "$year-$abbr[$mon]-$mday $hour:$min:$sec";
		return "$date: $message";
	}
	
	sub Print_Monitor {
		my $message = shift;
		$log_queue->enqueue("7&Statistics:Print_Monitor: $message");
		if ($options{monitor_mode} eq 'file'){
			open MON, ">> $options{monitor_file}";
			print MON "$message\n";
			close MON;
		} elsif ($options{monitor_mode} eq 'console'){
			print "$message\n";
		}
	}
}

sub StartThread{
	my ($source_id, $number) = @_;
	$log_queue->enqueue ("3&StartThread: Source ID: $source_id Number: $number");
	my $cnt = $thread_next_id{$source_id};
	for (my $i=0; $i< $number; $i++){
		$thread_count{$source_id}++;
		my $watched_migration = 0;
		$watched_migration = 1 if exists $ae_watch{$migration_jobs{$source_id}{ae_destination} };
		
		$cnt++;
		$thread_list{'MoveThread_'.$source_id."_".$cnt}=threads->create('Move_Thread',$source_id, $cnt, $watched_migration);
		$thread_list{'MoveThread_'.$source_id."_".$cnt}->detach();

	}
	$thread_next_id{$source_id} =  $cnt;
}

sub Takeover_Start{
	$log_queue->enqueue ("3&Takeover_Start: Startup");
	# &Check_Spec_Files;
	&Start_Takeovers;

	sub Start_Takeovers{
		$log_queue->enqueue ("4&Takeover_Start:Start_Takeovers: Startup");
		my $count = 0;
		my $active = 0;
		my $thread = 0;
		foreach my $to (keys %takeover_jobs){
			$count++;
			my ($row_id,
				$calling_ae,
				$called_ae,
				$start_date,
				$end_date,
				$cur_date,
				$custom_tag,
				$query_level,
				$query_model,
				$number_of_threads,
				$type,
				$spacing_time,
				$days_interval,
				$hour_period,
				$speed,
				$status) = split(':', $takeover_jobs{$to});
			if ( $status eq "Active" || $status eq "Running" || $status eq "Continuous"){
				if (! exists $takeover_status{$to}){
					$thread_list{'Takeover_'.$to}=threads->create('Takeover',$to);
					$thread_list{'Takeover_'.$to}->detach();
				} else {
					$thread++;
					$log_queue->enqueue ("7&Takeover_Start:Start_Takeovers: Found Active thread at source_id $to Status $takeover_status{$to} ");
				}
				if (! $update_tk){
					$thread_list{UpdateTakeoverStatus}=threads->create('UpdateTakeoverStatus');
					$thread_list{UpdateTakeoverStatus}->detach();
					
				}
			}
		}
		$log_queue->enqueue ("4&Takeover_Start:Start_Takeovers: Jobs $count, Active $active, Threads $thread End");
	}
	
	sub Takeover{
		my $row_id = shift;
		if ($takeover_status{$row_id} ne "Continuous"){
			$takeover_status{$row_id} ="Running"; 
			&UpdateJob($row_id,'status','Running');
		}												 											
		my $take_over_tags_study_file = "all_std.txt";
		my $take_over_tags_image_file = "all_img.txt";
		my $take_over_level = "STUDY";
		my $data_file_name="take_over_data.txt";
		my $end_file_name="take_over_end.txt";
		my $cmd_root =  "$imaginet_root\\mst\\exe\\take_over.exe "; 		
		my $next_date ;

		my $take_over_tags_path_study = "$imaginet_root\\mst\\exe\\$take_over_tags_study_file";
		my $take_over_tags_path_image = "$imaginet_root\\mst\\exe\\$take_over_tags_image_file";
		my $temp_take_over_tags_path = "$options{temp_dir}\\$take_over_tags_study_file.$row_id";
		
		$log_queue->enqueue ("3&Takeover:Takeover: Startup RowID: $row_id");

		my %current_dt;
		my ($row_id,
			$calling_ae,
			$called_ae,
			$start_date,
			$end_date,
			$cur_date,
			$custom_tag,
			$query_level,
			$query_model,
			$number_of_threads,
			$type,
			$spacing_time,
			$days_interval,
			$hour_period,
			$speed,
			$status,
			$dest_ae,
			$study_order,
			$study_limit) = split(':', $takeover_jobs{$row_id});
		#Fix intervals contradictions
		if ( $days_interval != int $days_interval ){
			$days_interval = int $days_interval;
			&UpdateJob($row_id,'days_interval',$days_interval);
		}
		if ($days_interval > 1){
			$hour_period = 24;
			&UpdateJob($row_id,'hour_period',24);
		} 
		if ($days_interval == 0){ 
			$days_interval = 1;
			&UpdateJob($row_id,'days_interval',$days_interval);
		};
		if ($cur_date < $start_date){
			$cur_date = $start_date;
			&UpdateJob($row_id,'cur_date',$cur_date);
			
		};
		# $status = "Running";
		# &UpdateJob($row_id,'status', "Running");
		my $period_num = 0;
		while (! $exit && ($status eq "Running" || $status eq "Continuous")){
			$log_queue->enqueue ("73&Takeover:Takeover: Status $status");
			#process another day 
			#read config for changes
			($row_id,
			$calling_ae,
			$called_ae,
			$start_date,
			$end_date,
			$cur_date,
			$custom_tag,
			$query_level,
			$query_model,
			$number_of_threads,
			$type,
			$spacing_time,
			$days_interval,
			$hour_period,
			$speed,
			$status,
			$dest_ae,
			$study_order,
			$study_limit) = split(':', $takeover_jobs{$row_id});
			if ($exit){next}
			# Loop if the migration is paused or something
			while ($speed < 1 || $system_speed == 0){
				last if $exit;
				($row_id,
				$calling_ae,
				$called_ae,
				$start_date,
				$end_date,
				$cur_date,
				$custom_tag,
				$query_level,
				$query_model,
				$number_of_threads,
				$type,
				$spacing_time,
				$days_interval,
				$hour_period,
				$speed,
				$status,
				$dest_ae,
				$study_order,
				$study_limit) = split(':', $takeover_jobs{$row_id});
				sleep 1;
				
				$log_queue->enqueue ("7&Takeover:Speed $speed or System Speed $system_speed");
			}
			if ($status ne "Running" || $exit){
				# Takeover no longer running close out the thread
				next;
			}
			if ( uc $custom_tag eq "NULL"){$custom_tag = ''};
			
			if ($type eq "Gradual"){
			
				# Gradual Takeover Stuff here				
				my $period_num= 0;
				my $hour_periods_limit = 24 / $hour_period;
				
				$cur_date = &CheckDate($cur_date);
				&UpdateJob($row_id, 'cur_date', $cur_date);	
				
				$next_date = &CheckDate($cur_date+$days_interval-1);
								
				if ($next_date > $end_date ){
					if ($cur_date > $end_date){
					$log_queue->enqueue ("3&Takeover:Takeover:Gradual Completed RowID: $row_id, Next Date: $next_date End Date: $end_date");
					$status = 'Complete';
					&UpdateJob($row_id, 'status', 'Complete');
					next;
					} else { $next_date = $end_date}
				}
				

				$log_queue->enqueue ("3&Takeover:Takeover:Gradual:Speed: $speed Exit: $exit Pernum: $period_num Hour Per Limit $hour_periods_limit");
				while (! $exit && $period_num < $hour_periods_limit){
					while ($speed < 1 ){
						last if $exit;
						($row_id,
						$calling_ae,
						$called_ae,
						$start_date,
						$end_date,
						$cur_date,
						$custom_tag,
						$query_level,
						$query_model,
						$number_of_threads,
						$type,
						$spacing_time,
						$days_interval,
						$hour_period,
						$speed,
						$status,
						$dest_ae,
						$study_order,
						$study_limit) = split(':', $takeover_jobs{$row_id});
						sleep 1;
					}					
					#process another hour
					if ( uc $custom_tag eq "NULL"){$custom_tag = ''};
					
					my $start_hour = $period_num * $hour_period;
					if ($start_hour > 23){$start_hour = 23}
					my $end_hour = $start_hour + $hour_period ;
					if ($end_hour > 23){$end_hour = 23}

					my $start_time = sprintf("%02d", $start_hour).":00:00";
					my $end_time = sprintf("%02d", $end_hour).":59:59";
					my $study_time_tag = "00080030 $start_time-$end_time\n";

					# Append study_time_tag to take_over_tags_file
					open(DAT, "< $take_over_tags_path_study") || die("Could not open file $take_over_tags_path_study");
					my @tags_data=<DAT>;
					close(DAT);

					# Add the study time tag only if the day is consisted of more then one period
					if ($hour_periods_limit > 1) {
						push @tags_data, $study_time_tag;
					}

					open(DAT,"> $temp_take_over_tags_path") || die("Cannot Open File $temp_take_over_tags_path");
					foreach my $data_line (@tags_data) {
						chomp($data_line);
						print DAT "$data_line\n";
					}
					close(DAT);

					
					
					# my $sys_cmd = $cmd_root . "-t \"$temp_take_over_tags_path\" -c $called_ae -a $calling_ae -l $query_level -m $query_model -b $cur_date -e $next_date ";
					my $sys_cmd = $cmd_root . "-t \"$temp_take_over_tags_path\" -c $called_ae -a $calling_ae -l $query_level -m $query_model -b $cur_date -e $next_date ";
					if ($custom_tag ne "") {
						$sys_cmd = $sys_cmd . " -C " . $custom_tag;
					}
					$log_queue->enqueue ("7&Takeover:Gradual:Cmd: $sys_cmd");
					my $result = `$sys_cmd`;
					sleep $spacing_time+1;
					
					$period_num++;
				}
				$cur_date  = $cur_date+$days_interval;	
				$cur_date = &CheckDate($cur_date);
				&UpdateJob($row_id, 'cur_date', $cur_date);	
			} else {
				#this is an NPD Takeover
				# just do this once and check the number of remaining
				# If remaining = 0 then set status = Complete;
				$log_queue->enqueue ("7&Takeover:NPD:Cmd: Start Cycle");
				if (&Check_Remaining($called_ae) == 0) {
					&UpdateJob($row_id,'status', "Complete");
					next;
				}
				
				if ( $study_limit eq ""){
					$study_limit = 5000;
				}
				# note add -r tag -o order
				my $dest = $dest_ae  eq "" ? $dest_ae : $calling_ae;
				if ($dest_ae  eq ""){$dest = $calling_ae}
				my $cmd = $cmd_root." -t \"$take_over_tags_path_image\" -a $dest -c $called_ae -l $query_level  -d $number_of_threads -n $study_limit -S $options{takeover_initial}";

				

				if ($start_date ne "") 
				{
					$cmd .= "  -b $start_date" ;
				}

				if ($end_date ne "") 
				{
					$cmd .= "  -e $end_date" ;
				}

				if ($study_order ne "") 
				{
					$cmd .= "  -o ".uc $study_order ;
				}
				
				if ($custom_tag ne "") 
				{
					$cmd .= "  -C $custom_tag" ;
				}				

				# if ($is_dup_mode) 
				# {
					# $cmd .= " -D" ;
				# }
				$cmd .= " > NULL ";
				$log_queue->enqueue ("7&Takeover:Cmd: $cmd");
				my $exit_code = system($cmd);
				if ($exit_code > 0){
					$log_queue->enqueue ("1&Takeover:NPD: Error with $cmd CODE $exit_code");
					sleep 60;
				}
				
				
			}
			
		}
		
		$log_queue->enqueue ("3&Takeover: Exiting RowID: $row_id, Cur Date: $cur_date End Date: $end_date Exit $exit");
		&UpdateJob($row_id,'status',"Complete");
		sleep 1;
		delete $takeover_status{$row_id};
		
		sub Check_Remaining {
			my $called_ae = shift;
			$log_queue->enqueue ("4&Takeover:Check_Remaining: Starting");
			my $exitstatus;
			$update_tk=1;
			my $conn =  DBI->connect( "dbi:Oracle:${db_service}", $DB_USERNAME, $DB_USER_PASSWORD ) || die  "Can't Open Input Database On Local Host";
			$conn ->{RaiseError} = 1;
			$conn ->{AutoCommit} = 0;
			$conn ->{ora_check_sql} = 0;
			$conn ->{RowCacheSize}  = 16;
			my $sel = "select count(*) from medistore.didb_studies_import i, 
			medistore.didb_sources s
			where source_id = source_db_uid 
			and source_ae = '$called_ae'
			and study_status = $options{takeover_initial}";
			$log_queue->enqueue ("7&Takeover:Check_Remaining: $sel");
			my @res = $conn->selectrow_array($sel);
			return @res[0];
		}
		
		sub CheckDate{
			my $check_date = shift;
			my @month_len = (31,28,31,30,31,30,31,31,30,31,30,31);
			$check_date = sprintf("%08d",$check_date);
			$log_queue->enqueue ("7&Takeover:CheckDate:Startup: $check_date");
			
			my $year = substr($check_date, 0,4);
			my $mon = substr($check_date, 4,2);
			my $day = substr($check_date, -2);
			my $leap = 0;
			if ($year % 100 != 0 && $year % 4 == 0 && $mon == 2){$leap=1;}
			while ($day > @month_len[$mon-1]+$leap){
				$day = $day - @month_len[$mon-1]-$leap;
				$mon++;
				if ($mon > 12){$year++; $mon = 1;}
				if ($year % 100 != 0 && $year % 4 == 0 && $mon == 2){$leap=1;}
				else {$leap = 0}
			}
			
			$check_date = sprintf("%04d", $year).sprintf("%02d",$mon).sprintf("%02d",$day);
			$log_queue->enqueue ("7&Takeover:CheckDate:Return: $check_date");
			return $check_date;
		}
		
		sub UpdateJob {
			my ($row_id, $field, $value) = @_;
			$log_queue->enqueue ("7&Takeover:UpdateJob: $row_id: $field: $value");


			my %map = ('row_id'=> 0,
				'calling_ae'=> 1,
				'called_ae'=> 2,
				'start_date'=> 3,
				'end_date'=> 4,
				'cur_date'=> 5,
				'custom_tag'=> 6,
				'query_level'=> 7,
				'query_model'=> 8,
				'number_of_threads'=> 9,
				'type'=> 10,
				'spacing_time'=> 11,
				'days_interval'=> 12,
				'hour_period'=> 13,
				'speed'=> 14,
				'status'=> 15,
				'dest_ae'=> 16,
				'study_order'=>17,
				'study_limit'=>18);
			my @fields_list = split(':',$takeover_jobs{$row_id});
			@fields_list[$map{$field}] = $value;
			my $line = join(':',@fields_list);
			$log_queue->enqueue ("7&Takeover:UpdateJob: $takeover_jobs{$row_id} ,,, $line");
			$takeover_jobs{$row_id} = $line;
			$takeover_update_queue->enqueue("$row_id:$field:$value");
		}
	}
	
	sub UpdateTakeoverStatus{
		$log_queue->enqueue ("4&Takeover:UpdateTakeoverStatus: Starting");
		my $exitstatus;
		$update_tk=1;
		my $conn =  DBI->connect( "dbi:Oracle:${db_service}", $DB_USERNAME, $DB_USER_PASSWORD ) || die  "Can't Open Input Database On Local Host";
		$conn ->{RaiseError} = 1;
		$conn ->{AutoCommit} = 1;
		$conn ->{ora_check_sql} = 0;
		$conn ->{RowCacheSize}  = 16;

		while (! $exitstatus){
			my $update = $takeover_update_queue->dequeue();
			if ($update eq 'exit'){$exitstatus = 1}
			else {
				my ($row_id, $field, $value) = split(':',$update);
				my $new_value;
				if (substr($field, -4) eq "date"){
					$new_value = "to_date('$value', 'YYYYMMDD')";
				} else {
					$new_value= "'$value'";
				};
				my $sel = "update medistore.usc_mig_take_over set $field = $new_value where row_id = $row_id";
				$log_queue->enqueue ("7&Takeover:UpdateTakeoverStatus: $field = $new_value where row_id = $row_id");
				$conn->do($sel);
			}
			# need load after every up date
			my $list = join(', ', @takeover_fields);
			my $sel  = "select $list from medistore.usc_mig_take_over";
			my $sth=$conn->prepare($sel);
			$sth->execute();
			while (my @results = $sth->fetchrow_array()){
				my $line = join(':',@results) ;
				$log_queue->enqueue ("7&Get_Mig:Takeover: $line");
				$takeover_jobs{$results[0]} = $line;
				
			}
		}
		$conn->disconnect();
	}	

	sub Check_Spec_Files {
		
		&Add_Tags("00101002");
		&Add_Tags("00100021");

		
		sub Add_Tags {
			my $tag = shift;
			my @data=($tag);
			my @files = ("all_img.txt","all_std.txt","all_study.txt");
		
			foreach  my $file (@files){
				my $path = $imaginet_root."mst\\exe\\$file";
				open FILE, "< $path";
				my $found = 0;
				$log_queue->enqueue ("7&Takeover:Check_Spec_Files: Checking for tag $tag in File $file");
				while (<FILE>){
					chomp;
					if (m/^00100021/){$found = 1; last}
					push @data, $_;
					# print "$_\n";
				}
				close FILE;
				$log_queue->enqueue ("7&Takeover:Check_Spec_Files: Found tag $tag in File $file");
				my $backup = $path.".orig";

				if (! $found){
					if (! -e $backup) {
						copy ($path, $backup)|| $log_queue->enqueue ("1&Takeover:Check_Spec_Files Filed to backup $path");
					} 				
					open FILE, "> $path" || $log_queue->enqueue ("1&Takeover:Check_Spec_Files Filed to backup $path");
					foreach my $line (@data){
						print FILE "$line\n";
					}
					close FILE;
				}
			
			}		
		}
	}

	sub ChangeDateFormat{
		my $date_var_ref = $_[0];
		my $rc = 0;
		if ($$date_var_ref =~ m/^\d{8}$/){
			$$date_var_ref = substr($$date_var_ref,0,4) . '-' . substr($$date_var_ref,4,2) . '-' . substr($$date_var_ref,6,2);
			$rc = 1;
		}
	}
}

sub Fast_Migration {	

	my $pogram_base = "%imaginet_root%";
	sub Fast_Scheduler{
		
	};
	
	sub Fast_Check{
		if ($fast_run_status ){

		} else {
	
		}
	}

	sub Start_Fast{
		my $ctrl=&Update_Control_File;
		$fast_run_status = 1;
		my $cmd = "start /B \"\" %imaginet_root%/mst/exe/store_util.exe -f $ctrl";
		$log_queue->enqueue ("6&Fast:Start_Fast:Statement:$cmd");
		`$cmd`;
	};
	
	sub Stop_Fast{
		my $cmd = "taskkill /IM store_util.exe /F";
		$log_queue->enqueue ("6&Fast:Stop_Fast:Statement:$cmd");
		$fast_run_status = 1;
		`$cmd`;
	};
	sub Update_Control_File {
		my $template_base = "\\cfg\\MTest\\";
		my $template = "MTest_store_params_iSite";	
		return $template_base.$template;
	};
	

}

sub Move_Thread {
	my ($source_id, $thread_number, $watched_migration) = @_;
	$log_queue->enqueue ("1&Move_Thread::Starting:$source_id:$thread_number");
	my $tx =0;
	my ($sec,$min,$hour,$mday,$mon,$year,$wday,$yday,$isdst) = localtime($start_time);
	$year += 1900;
	$mday = sprintf("%02d", $mday);
	$hour = sprintf("%02d", $hour);
	$min = sprintf("%02d", $min);
	$sec = sprintf("%02d", $sec);
	$mon ++;
	my $date = "$year$mon$mday$hour$min$sec";
	my $serial_number =0;
	my $study_status = $options{status_success};
	my $filename = "$options{temp_dir}\\SUID_Thread_".$source_id."_".$thread_number.".txt";
	
	while (! $exit) {
		while ($migration_jobs{$source_id}{speed} == 0 || $system_speed == 0){
			sleep 1;
			$log_queue->enqueue ("6&Move_Thread::Stop: Thread $thread_number: Serial $serial_number: Speed $migration_jobs{$source_id}{speed} System Speed: $system_speed");
		}	
		my $item = $processing_queue{$source_id}->dequeue();


		$serial_number++;
		my ($stuid, $study_db_uid, $time, $end_time, $attempt, $item_source_id ) = split(':',$item);
		if ($item_source_id ne $source_id){$log_queue->enqueue( "3&Move_Thread::Mismatch $item_source_id , $source_id");}
		if ($stuid eq "exit"){last};

		if ($attempt > $options{retry_limit}){			
			$update_queue->enqueue("$stuid:Failed:$source_id:Move");
			$log_queue->enqueue ("6&Move_Thread:Failed: $thread_number, $serial_number, $stuid, Failure, $attempt of $migration_jobs{$source_id}{retry_limit} retries");
			next;	
		}
		$attempt++;
		my $output;
		my $output;
		my $move;
		my $tag;
		my $watch_line;
		my $tool = 1;
		$log_queue->enqueue("7&Move_Thread:Processing: $thread_number: $serial_number: Processing $stuid, $time");
		#process the study
		# need to look into moving the method into the job.
		if ($migration_jobs{$source_id}{method} == 1) {
			$move = "movescu.exe -to 600 -td $migration_jobs{$source_id}{move_time_out} -ll warn -S -k 0008,0052=\"STUDY\" -k 0020,000D=\"$stuid\" -aet $migration_jobs{$source_id}{ae_calling} -aem $migration_jobs{$source_id}{ae_destination} -aec $migration_jobs{$source_id}{ae_source} $migration_jobs{$source_id}{source_ip} $migration_jobs{$source_id}{source_port}";
			$tool = 0;
		} elsif ($migration_jobs{$source_id}{method} == 4)  {
			$move = "movescu.exe -to 600 -td $migration_jobs{$source_id}{move_time_out} -ll warn -S -k 0008,0052=\"STUDY\" -k 0008,0050=\"$stuid\" -aet $migration_jobs{$source_id}{ae_calling} -aem $migration_jobs{$source_id}{ae_destination} -aec $migration_jobs{$source_id}{ae_source} $migration_jobs{$source_id}{source_ip} $migration_jobs{$source_id}{source_port}";
			$tool = 0;
		} elsif ($migration_jobs{$source_id}{method} == 5) {
			$tag =  "00080050 $stuid\n0020000D\n";
			$move = "Tool_Query.exe -a $migration_jobs{$source_id}{ae_calling} -c $migration_jobs{$source_id}{ae_source} -l STUDY -T -t \"$filename\"";
		} elsif ($migration_jobs{$source_id}{method} == 0) {
			$tag =  "0020000D $stuid";
			$move = "Tool_Move.exe -a $migration_jobs{$source_id}{ae_calling} -c $migration_jobs{$source_id}{ae_source} -d $migration_jobs{$source_id}{ae_destination} -m STUDY_ROOT -l STUDY -T -t $filename";
			$watch_line = "$source_id:$migration_jobs{$source_id}{ae_destination}:0000:"; 
		} elsif ($migration_jobs{$source_id}{method} == 2) {
			$move = $stuid;
		} elsif ($migration_jobs{$source_id}{method} == 3) {
			$tag =  "00080018 $stuid";
			$move = "Tool_Move.exe -a $migration_jobs{$source_id}{ae_calling} -c $migration_jobs{$source_id}{ae_source} -d $migration_jobs{$source_id}{ae_destination} -m STUDY_ROOT -l IMAGE -T -t $filename";
		}		
		
		if ($tool ){
			open (SUID, "> $filename");
			print SUID "$tag ";
			close SUID;	
		}

		$log_queue->enqueue ("6&Move_Thread:$thread_number, $serial_number, $move");
		$log_queue->enqueue ("1&Move_Command:$thread_number, $serial_number, $move");
		$update_queue->enqueue("$stuid:Starting:$source_id:Move_Thread");
		if (! $simulate){
			if ($options{delete_first} && $study_db_uid){
			
				my $cmd = "%imaginet_root%\\mst\\exe\\delete_driver.exe -cmd DeleteStudy -std_dbuid $study_db_uid";
				$log_queue->enqueue ("6&Move_Thread:delete_first: $cmd");
				`$cmd`;
			}		
			my $child_pid = open(my $from_kid,   "-|", $move) // die "Can't fork: $!";
			if ($watch_line  && $watched_migration && $options{move_watch}){
				$watch_data{$stuid} = $watch_line.$child_pid.":0:".time;
			}					
			while (my $line = <$from_kid>){
				$output=$output.$line;
			}
		} else {sleep 2;
			$output = "Success";
		}
		if ($migration_jobs{$source_id}{method} == 5){
			&Parse_Output( $output);					
		}
		# print "$output\n";
		if ($migration_jobs{$source_id}{method} == 2) {
			$log_queue->enqueue("7&Move_Thread:$thread_number, $serial_number, $output");	
		}
		SetStatus($thread_number, $serial_number, $output,$stuid,$time,$attempt,$source_id);
		
		if ($tool){
			unlink $filename;
		}
		
		sleep $options{sleep_interval};
			
	}		
	$log_queue->enqueue("3&Move_Thread: $thread_number: $serial_number: Received Exit");
	$thread_count{$source_id}--;
	
	sub Parse_Output{
		my $output = $_[0];
		my @lines = split('\n','\n');
		my $ready =0;
		foreach my $line (@lines){
			$log_queue->enqueue("1&line $line");
			if ($line =~ m/^Study.*/){
				$ready = 1;
			} else {next}
			my $suid = $line;
			$suid =~ s/"//g;
			$suid =~ s/^.*: //;
			$log_queue->enqueue("1&$suid");
		}
	}
	
	sub SetStatus{
		my ($thread_number, $serial_number, $output,$stuid,$time,$attempt,$source_id) = @_;
		$log_queue->enqueue ("7&Move_Thread:SetStatus: thread-$thread_number, Ser-$serial_number, Stuid-$stuid,Time-$time,Attempt-$attempt, Src-$source_id)");
		if ($output =~ m/Success/){
			$update_queue->enqueue("$stuid:Success:$source_id:SetStatus");
			$success_count++;
		} else {
			$retry_queue->enqueue("$stuid:0:$time:".time.":$attempt:$source_id");
			$update_queue->enqueue("$stuid:Retry:$source_id:SetStatus");
			$failed_count++;
		}
	}
}

sub Retry(){
	my $retry_limit;
	while (defined(my $item = $retry_queue->dequeue())){
		my $now = time;
		my ($stuid, $study_db_uid, $time, $end_time, $attempt, $source_id) = split(':',$item);
		$log_queue->enqueue ("3&Retry:Dequeue: $stuid, $time, $end_time, Att- $attempt, ID- $source_id");
		
		{ 
			lock (%migration_jobs);
			$retry_limit = $migration_jobs{$source_id}{retry_limit}
		}
		# if ($source_id eq ''){print "Error Source ID Missing\n";}
		my $sleep_time =  $options{retry_interval} - ($now - $end_time ) ;
		$log_queue->enqueue ("6&Retry:Retry Attemp $attempt, $stuid, $time, End_time $end_time, Now $now, Sleep $sleep_time Retry Limit $retry_limit");
		if ($sleep_time < 0){$sleep_time = 0};
		if ($attempt >= $retry_limit){
			$log_queue->enqueue ("3&Retry: $stuid, $time, Failed, Source ID- $source_id");
			$update_queue->enqueue("$stuid:Failed:$source_id:Retry");
		} else {
			
			$update_queue->enqueue("$stuid:Retry:$source_id:Retry");
			if ($sleep_time >0){
				$retry_queue->insert(0,$item);
				sleep $sleep_time;
			} else {
				$log_queue->enqueue ("6&Retry:Ready $stuid, $time, Attempt- $attempt, Source ID- $source_id");
				$processing_queue{$source_id}->insert(0,"$stuid:$study_db_uid:$time:".time.":$attempt:$source_id");
			}
		}
	}
}

sub DB_Status_Check(){

	my $conn;
	my $sel;

	$conn =  DBI->connect( "dbi:Oracle:${db_service}", $DB_USERNAME, $DB_USER_PASSWORD ) || sub {print "Can't Open Input Database On Local Host"};
	$conn ->{RaiseError} = 1;
	$conn ->{AutoCommit} = 1;
	$conn ->{ora_check_sql} = 0;
	$conn ->{RowCacheSize}  = 16;	
	$sel = "select source_id from medistore.usc_mig_migrations where status = 'Active'";
	my $ref = $conn->selectall_arrayref($sel,{ Slice => {} });
	foreach my $id ( @$ref ) {
		my $i = $id->{SOURCE_ID};
		$sel = "update medistore.didb_studies_import set study_status = $options{status_initial} where
		source_id = $i and 
		study_instance_uid not in (select study_instance_uid from medistore.didb_studies) and study_status = $options{status_success}";
		$conn->do($sel);
		$sel = "update medistore.didb_studies_import set study_status = $options{status_initial} where 
		source_id = $i
		and study_status = $options{status_success}
		and study_instance_uid in 
		(select s.study_instance_uid 
		from medistore.didb_studies_import i, medistore.didb_studies s
		where s.study_instance_uid = i.study_instance_uid
		and s.number_of_study_images < i.number_of_study_images)";
		$conn->do($sel);
	}
}

sub Update(){
	my $conn;
	my $sel;
	my $update_start;

	$conn =  DBI->connect( "dbi:Oracle:${db_service}", $DB_USERNAME, $DB_USER_PASSWORD ) || sub {print "Can't Open Input Database On Local Host"};
	$conn ->{RaiseError} = 1;
	$conn ->{AutoCommit} = 1;
	$conn ->{ora_check_sql} = 0;
	$conn ->{RowCacheSize}  = 16;
	my $update  = "update medistore.didb_studies_import set study_status = ?, time_ended = sysdate
			where study_instance_uid =? and source_id = ?";
	my $update_start  = "update medistore.didb_studies_import set time_started = sysdate
			where study_instance_uid =? and source_id = ?";			
	my $sth_up =$conn->prepare($update);
	my $sth_upstart =$conn->prepare($update_start);
	
	

	while (defined(my $item = $update_queue->dequeue())) {
		# my $now = time;
		
		# my ($sec,$min,$hour,$mday,$mon,$year,$wday,$yday,$isdst) = localtime(time);
		# $year += 1900;
		# $mday = sprintf("%02d", $mday);
		# $hour = sprintf("%02d", $hour);
		# $min = sprintf("%02d", $min);
		# $sec = sprintf("%02d", $sec);
		# my $date = "$year-$abbr[$mon]-$mday $hour:$min:$sec";	
		my ($stuid, $status_code, $source_id, $sub_name) =split(':',$item);
		$log_queue->enqueue("6&Update: $stuid, $status_code, $status{$status_code}, $source_id, $sub_name");	


		# write the results to the database 
		if (! $source_id){print "Error No source id from  $stuid, $status_code, $status{$status_code}, $source_id, $sub_name\n";}
		$sel = "update medistore.didb_studies_import set study_status = $status{$status_code}, time_ended = sysdate where study_instance_uid = \'$stuid\' and source_id = $source_id";
		$update_start  = "update medistore.didb_studies_import set time_started = sysdate where study_instance_uid = \'$stuid\' and source_id = $source_id";	
		
		if (! $simulate){
			if ($status_code eq "Starting"){
				$sth_upstart->execute($stuid, $source_id);
				$log_queue->enqueue("7&Update: $update_start");
			} else {		
				$sth_up->execute($status{$status_code}, $stuid, $source_id);
				$log_queue->enqueue("7&Update: $sel");
			}
		}
		
	}

	$conn->disconnect();
		
}

sub CleanUp(){
	sleep 1;
	my $processing = 1;
	while ($processing || $retry_queue->pending()){
		my $proc = 0;
		foreach my $source_id (keys %migration_jobs){
			if($processing_queue{$source_id}->pending()){$proc = 1;} 
		}
		$processing = $proc;
		sleep 1;
	}
	
	$log_queue->enqueue("6&Finished Clean Up");
	$log_queue->enqueue("6&exit");
	$email_queue->enqueue("exit|exit|exit");
	sleep 1;
	$exit++;
}

sub Startup(){
	$log_queue->enqueue("6&Startup:Starting");
	#load the Options from file or with command line override
	&GetLineOptions;

	&LoadOptions;
	&SaveOptions;
	&Scheduler;	
	#Start up the logging thread
	sleep 3;
	
	&Check_Spec_Files;
	
	$thread_list{LogProcessor}= threads->create(\&LogProcessor);
	$thread_list{LogProcessor}->detach();
	$thread_list{Partials}= threads->create(\&Partials);
	$thread_list{Partials}->detach();
	$thread_list{Statistics}= threads->create(\&Statistics);
	$thread_list{Statistics}->detach();
	$thread_list{Retry}= threads->create(\&Retry);
	$thread_list{Retry}->detach();
	$thread_list{Check_Space}= threads->create(\&Check_Space);
	$thread_list{Check_Space}->detach();
	$thread_list{Send_Mail}= threads->create(\&Send_Mail);
	$thread_list{Send_Mail}->detach();
	$thread_list{Monitor}= threads->create(\&Monitor);
	$thread_list{Monitor}->detach();
	#start up the processing threads
	if (! -d $options{temp_dir}){
		mkdir $options{temp_dir}; 
	}

	my $conn =  DBI->connect( "dbi:Oracle:${db_service}", $DB_USERNAME, $DB_USER_PASSWORD ) || die  "Can't Open Input Database On Local Host";
	$conn ->{RaiseError} = 1;
	$conn ->{AutoCommit} = 1;
	$conn ->{ora_check_sql} = 0;
	$conn ->{RowCacheSize}  = 16;

	foreach my $source_id (keys %migration_jobs){
		my @r = $conn->selectrow_array("select source_db_uid  from medistore.didb_sources 
		where source_ae = '$migration_jobs{$source_id}{ae_destination}'");	
		if (! $r[0] && $options{db_check_status}) {
			my $message = "Warning Destination AE $migration_jobs{$source_id}{ae_destination} Not Found in sources AND DB check enabled";
			$log_queue->enqueue ("5&$message");
			if ($options{monitor_mode} eq 'file'){
				open MON, ">> $options{monitor_file}";
				print MON "$message\n";
				close MON;
			} else {
				print "$message\n";
			}
		};
		my $filter;
		if ($options{custom_tag}){ 
			$filter = " and custom_tag = '$options{custom_tag}' ";
		}
		my $sel = "select count(*) from medistore.didb_studies_import
		where study_status = $options{status_initial} 
		and source_id = '$source_id' $filter";
		my @result = $conn->selectrow_array($sel);
		$remaining{$source_id} = $result[0];	
	}
	
	# populate the ae titles to watch
	my $sth = $conn->prepare("select source_ae, source_db_uid from medistore.didb_sources");
	$sth->execute();
	while (my @results = $sth->fetchrow_array()){
		$ae_watch {$results[0]} = $results[0];
	};	
	
	my $sth = $conn->prepare("select fs_name from medistore.DIDB_FIR_FS");
	$sth->execute();
	while (my @results = $sth->fetchrow_array()){
		push @drive_list, $results[0];
	};
	$conn->disconnect();

	$thread_list{Update}=threads->create(\&Update);
	$thread_list{Update}->detach();
	$log_queue->enqueue("6&Startup:Complete");
}

sub Utils(){
	
	sub ThreadChecker {
		foreach my $thread_name (keys %thread_list){
			if ( $thread_list{$thread_name} ){
				if (! $thread_list{$thread_name}->is_running()){
					$log_queue->enqueue ("1&ThreadChecker:$thread_name is not running");
				} 
			}else {$log_queue->enqueue ("1&ThreadChecker:$thread_name is not defined");}
			
		}
	}
	
	
	sub LogProcessor{
		while (defined(my $item = $log_queue->dequeue())) {
			my ($level, $text) = split('&',$item);
			my ($sec,$min,$hour,$mday,$mon,$year,$wday,$yday,$isdst) = localtime(time);
			$year += 1900;
			$mday = sprintf("%02d", $mday);
			$hour = sprintf("%02d", $hour);
			$sec = sprintf("%02d", $sec);
			$min = sprintf("%02d", $min);
			
			my $date = "$year-$abbr[$mon]-$mday $hour:$min:$sec";	
			
			if ($options{logging}) {
				
				if (($level <= $options{logging} && $options{logging} != 8) || ($level == 8)){
					my @pkg = split(':',$text);
					if (defined $logging_packages{uc $pkg[0]} || uc $options{log_package} eq 'ALL'){
						if ($options{log_mode} eq "console"){
							print "$date: $text\n"; 
						} else {
							open (LOG, ">> $options{log_file}");
							print LOG "$date: $level: $text\n";
							close LOG;
						};
					}
				}

			}
			if ($text eq "exit"){last;};
		}
	}

	sub Check_Space{
		while (! $exit){
			sleep 10;
			my $limit_reached =0;
			# print "checking\n";
			if($options{free_space_check}){
				foreach my $drive (@drive_list){
					my $space_command = "fsutil volume diskfree ".$drive;
					my $space = `$space_command`;
					my @info = split(/\n/,$space);
					my $free_space = 0;
					my $capacity =0;
					my $free;
					foreach my $row (@info){
						chomp($row);
						# print "$row\n\n\n";
						if ($row =~ m/Error/){
							$free = $free_space_limit*1024*1024*1024;
							next;
						}
						my ($type, $space) = split(':',$row);
						$space =~ s/\W*//;
						$space =~ s/\(.*\)//;
						# print "Free Space $drive, $free\n";
						if ( $row =~ m/.*free.*/){$free_space = $space;	}
						if ( $row =~ m/.*# of bytyes.*/){$capacity = $space;}
						if ( $row =~ m/.*avail.*/){	$free = $space;	}
					}
					if ($free < $free_space_limit*1024*1024*1024){
						if ($options{free_space_check}){
							$limit_reached ++;
							$log_queue->enqueue("1&Check_Space:Limit Reached: $drive, $free GB");
							print "Free Space: $drive, Free: $free Limit: $free_space_limit GB\n";
						}
					} 

					$log_queue->enqueue("7&Check_Space: $drive, $free GB");

				}
				if ($limit_reached){
					$free_space_pause = 1;
				} else {
					$free_space_pause = 0;
				}
			} 
		}
	}

	sub SaveOptions{
		$log_queue->enqueue("7&SaveOptions:Startup");
		my ($key, $value, $exit_on_save);
		# return;
		&Post_Mig;
		
		sub Post_Mig{
			$log_queue->enqueue("7&SaveOptions:Post_Mig");
			my $conn =  DBI->connect( "dbi:Oracle:${db_service}", $DB_USERNAME, $DB_USER_PASSWORD ) || die  "Can't Open Input Database On Local Host";
			$conn ->{RaiseError} = 1;
			$conn ->{AutoCommit} = 1;
			$conn ->{ora_check_sql} = 0;
			$conn ->{RowCacheSize}  = 16;
			my $sel = "Select source_id from medistore.usc_mig_migrations";
			my $sth = $conn->prepare($sel);
			my %sources;	
			$sth->execute();
			while (my @res = $sth->fetchrow_array()){
				$sources{@res[0]} = @res[0];
			}
			# updates migration jobs and Report Erroneus Missing ones.
			foreach my $mig (keys %migration_jobs){
				foreach my $mig_key (sort keys %mig_default){
					my $sel = "update medistore.usc_mig_migrations					
					set $mig_key = '$migration_jobs{$mig}{$mig_key}'
					where source_id = '$mig'";
					$log_queue->enqueue("7&SaveOptions:migrations:$key = $options{$key} for $options_descriptions{$key}: $sel");
					$conn->do($sel);
				}
			}
	
			
			# $conn->do("truncate table medistore.USC_MIG_OPT_DETAILS");
			
		}
		
	}

	sub LoadOptions{
		&Get_Mig;

		sub Get_Mig{
			my $conn =  DBI->connect( "dbi:Oracle:${db_service}", $DB_USERNAME, $DB_USER_PASSWORD ) || die  "Can't Open Input Database On Local Host";
			$conn ->{RaiseError} = 1;
			$conn ->{AutoCommit} = 1;
			$conn ->{ora_check_sql} = 0;
			$conn ->{RowCacheSize}  = 16;
			if (! $db_setup_complete) {&DB_Setup;
				
			}
			&Make_Views();
			$log_queue->enqueue ("6&Get_Mig: Opening the DB");
			my @mig_fields;
			my %mig_map;
			my $count =0;
			foreach my $key (sort keys %mig_default){
				push @mig_fields, $key;
				$mig_map{$key} = $count;
				$count++;
			}
			my %operations = (
				'usc_mig_migrations'=>\@mig_fields,
				'usc_mig_options'=>\@option_fields,
				'usc_mig_schedules'=>\@schedule_fields,
				'usc_mig_take_over'=>\@takeover_fields,
				);
			my %jobs: shared;
			foreach my $table (keys %operations){
				my @fields = @{$operations{$table}};
				my $list = join(', ', @fields);
				my @res = $conn->selectrow_array("select count(*) from medistore.$table");
				if ($table eq "usc_mig_options"){
					if (@res[0] == 0){next;}
				} elsif ($table eq "usc_mig_schedules"){
					if (@res[0] >0){
						@schedule = ();					
					} else {next;}
				} 
			
							
				my $sel  = "select $list from medistore.$table";
				$log_queue->enqueue ("7&Get_Mig: $sel");
				my $sth = $conn->prepare($sel);
				$sth->execute();
				while (my @results = $sth->fetchrow_array()){
					if ($table eq "usc_mig_options"){
						$options{@results[0]} = @results[1];
						$log_queue->enqueue ("7&Get_Mig:Options: $results[0] = $results[1]");
						if (@results[0] eq "log_package" ){
							my @packages = split(",",uc $options{log_package});
							undef %logging_packages;
							foreach my $pkg (@packages){
								$pkg =~ s/^\s+|\s+$//g;
								$logging_packages{$pkg} = 1;
							}
						}
					} elsif ($table eq "usc_mig_migrations"){
						my %data:shared ;
						my $source_id = @results[$mig_map{source_id}];
						if (! exists $loaders{$source_id}){
							$loaders{$source_id} = "new";
						}
						if ( exists $migration_jobs{$source_id}){
							$data{processes_current} = $migration_jobs{$source_id}{processes_current};
						}
						for (my $index=0; $index < scalar @fields; $index++){
							my $key = @fields[$index];
							$data{$key} = @results[$index];
						}
						$log_queue->enqueue ("7&Get_Mig:Migrations Imported");
						
						$jobs{$source_id} = \%data;
						
					} elsif ($table eq "usc_mig_schedules"){
						my $line = join(':',@results) ;
						$log_queue->enqueue ("7&Get_Mig:Schedules: $line");
						push @schedule, $line;
					} elsif ($table eq "usc_mig_take_over"){
						my $line = join(':',@results) ;
						$log_queue->enqueue ("7&Get_Mig:Takeover: $line");
						$takeover_jobs{$results[0]} = $line;
					}
				}

			}
			{
				lock(%migration_jobs);
				%migration_jobs = %jobs;
			}
			
			if (! $options{'server_name'}){
				my $sel = "SELECT value FROM cfg.cfg_repository WHERE path_segment='imaginet\\system\\applications\\medistore\\general\\fir_node'";
				my @res = $conn->selectrow_array($sel);
				$options{'server_name'}= $res[0];
				$sel = "update medistore.usc_mig_options set option_value= '$options{server_name}' where option_key = 'server_name'";
				$log_queue->enqueue ("8&Get_Mig:Options: $sel");
				$conn->do($sel);
			}


			sub DB_Setup {
				if ($clean_tables){
					&Drop_Table("USC_MIG_SERVERS");
					&Drop_Table("USC_MIG_CUSTOMERS");
					&Drop_Table("USC_MIG_OPTIONS");
					&Drop_Table("USC_MIG_FAST");
					&Drop_Table("USC_MIG_MIGRATIONS");
					&Drop_Table("USC_MIG_EVENTS_DETAILS");
					&Drop_Table("USC_MIG_EVENTS");
					&Drop_Table("USC_MIG_SCHEDULES");
					&Drop_Table("USC_MIG_TAKE_OVER");
					&Drop_Table("USC_MIG_SOT");
					&Drop_Table("USC_MIG_JOBS");
					&Drop_Table("USC_MIG_OPT_DETAILS");
					$exit = 1;
				}
				
				$db_setup_complete= 1;
				$log_queue->enqueue ("6&DB_Setup: Setting Up the DB");
				my $sel = "CREATE OR REPLACE FUNCTION medilink.get_pids (
					i_dbid IN varchar2)
					  RETURN VARCHAR2
					IS
					  l_pids  VARCHAR2(4000) := NULL;
					BEGIN
					  FOR cur_rec IN (SELECT val_id MRN, val_assign_auth_name ISSUER FROM medilink.mdb_rep_cx_field WHERE dbid = i_dbid and column_dbid = 101 order by 1, 2)
					  LOOP
						l_pids := l_pids || '~' || cur_rec.MRN || case when cur_rec.ISSUER is null then null else '^^^' || cur_rec.ISSUER end;
					  END LOOP;
					  RETURN ltrim(l_pids, '~');
					END;";
					&Conn_Do($sel);

				#	Runing this now to catch a badly named sequence.
					&Make_Seq("USC_MIG_SERVERS_ID" );
				if (! &Check_Table('USC_MIG_OPT_DETAILS')){
					my $sel = "create table medistore.USC_MIG_OPT_DETAILS (
						object_id number PRIMARY KEY,
						key varchar2(20),
						name varchar2(120),
						value varchar2(120)
					) tablespace MEDISTORE_SMALL";
					&Conn_Do($sel);
				}  else {
					&Conn_Do("truncate table medistore.USC_MIG_OPT_DETAILS ");

				}
				my $count = 0;
				foreach my $data (@options_details){
					$count++;
					my ($key, $name, $value) = split(':', $data);
					$log_queue->enqueue("7&SaveOptions:Post_Mig:Options_details $key, $name, $value");
					my $sel = "insert into medistore.USC_MIG_OPT_DETAILS
					(object_id, key, name, value) values
					($count, '$key', '$value', '$value' )";
					&Conn_Do($sel);
				};			
				if (! &Check_Table('USC_MIG_SERVERS')){
					my $sel = "create table medistore.USC_MIG_SERVERS (
						site_id number PRIMARY KEY,
						site_name varchar2(32),
						site_ip varchar2(19),
						site_link varchar2(16),
						user_name varchar2(128),
						CUSTOMER_EMAIL	VARCHAR2(256 BYTE),
						CUSTOMER_NAME	VARCHAR2(128 BYTE),
						CUSTOMER_PHONE	VARCHAR2(32 BYTE),
						SERVER_NAME VARCHAR2(32 BYTE),
						ACTIVE VARCHAR2(1 BYTE)	,
						LASTSYNC NUMBER default 0
					) tablespace MEDISTORE_SMALL";
					&Conn_Do($sel);
					
					$sel = "SELECT value FROM cfg.cfg_repository 
						WHERE path_segment='imaginet\\system\\applications\\medistore\\general\\fir_node'";
					$log_queue->enqueue ("7&DB_Setup: $sel");
					my @res = $conn->selectrow_array($sel);
					$sel = "insert into medistore.USC_MIG_SERVERS (site_id, site_name, site_ip, site_link, user_name, server_name)
					values (0, 'This Site', '127.0.0.1', '', 'System', '@res[0]')";
					&Conn_Do($sel);
				} 

				if (! &Check_Table('USC_MIG_FAST')){
					my $sel ="  create table medistore.USC_MIG_FAST 
					(ROW_ID NUMBER,
					CALLED_AE VARCHAR2(16),
					CALLING_AE VARCHAR2(16),
					DESCRIPTION VARCHAR2(32),
					STATUS VARCHAR2(16),
					SPEED NUMBER
					) tablespace MEDISTORE_SMALL";
					&Conn_Do($sel);
					my $insert = "insert into medistore.USC_MIG_FAST  
					(ROW_ID,
					CALLED_AE,
					CALLING_AE,
					DESCRIPTION,
					STATUS,
					SPEED
					) values ('1', 'Please Update','Please Update','Please Update','Inactive','0') 
					";
					&Conn_Do($insert);
				}
				if (! &Check_Table('USC_MIG_JOBS')){
					my $sel ="create table medistore.USC_MIG_JOBS
					(JOB_ID	NUMBER PRIMARY KEY,
					JOB_TYPE VARCHAR2(16),
					SOURCE_ID NUMBER,
					STATUS VARCHAR2(16 BYTE),
					PROGRESS NUMBER,
					TIME_ENDED DATE,
					TIME_STARTED DATE,
					DESCRIPTION VARCHAR2(64 BYTE),
					DETAILS VARCHAR2(1024)
					) tablespace MEDISTORE_SMALL";
					&Conn_Do($sel);
					&Make_Seq('USC_MIG_JOB_ID');
				}				
				if (! &Check_Table('USC_MIG_SOT')){
					my $sel ="create table medistore.USC_MIG_SOT (
						ROW_ID NUMBER ,
						SOURCE_ID NUMBER,
						STUDY_INSTANCE_UID VARCHAR(256),
						NUMBER_OF_STUDY_IMAGES NUMBER,
						MODALITY VARCHAR2(32),
						ACCESSION_NUMBER VARCHAR2(64),
						STUDY_DATE VARCHAR2(32),
						FIRST_NAME VARCHAR2(64),
						LAST_NAME VARCHAR2(64),
						MIDDLE_NAME VARCHAR2(64),
						SEX VARCHAR(8),
						DOB VARCHAR(16),
						PATIENT_ID VARCHAR2(256),
						ISSUER VARCHAR2(128),
						CUSTOM_1 VARCHAR2(128),
						CUSTOM_2 VARCHAR2(128),
						CUSTOM_3 VARCHAR2(128),
						CUSTOM_4 VARCHAR2(128),
						PREFIX VARCHAR2(32),
						SUFFIX VARCHAR2(32)
					)  tablespace MEDISTORE_LARGE  ROW STORE COMPRESS ADVANCED";
					&Conn_Do($sel);			
					&Make_Seq('USC_MIG_SOT_ROW');
					$sel = "create index medistore.USC_MIG_SOT_STUID on medistore.USC_MIG_SOT(STUDY_INSTANCE_UID)  tablespace MEDISTORE_LARGE";
					&Conn_Do($sel);		
					$sel = "create index medistore.USC_MIG_SOT_ROW on medistore.USC_MIG_SOT(ROW_ID)  tablespace MEDISTORE_MEDIUM_INX";
					&Conn_Do($sel);	
				}
				if (! &Check_Table('USC_MIG_MIGRATIONS')){
					my $sel = "create table medistore.USC_MIG_MIGRATIONS
					(source_id varchar2(24),
					ae_destination varchar2(20),
					ae_calling varchar2(20),
					ae_source varchar2(20),
					description varchar2(64),
					source_ip varchar2(24),
					source_port number,
					custom_tag varchar(24),
					processes number,
					rate number,
					retry_limit number,
					retry_partial number,
					method number,
					sort_order varchar2(8),
					speed number,
					status_code number,
					custom_tag_sort varchar2(8),
					debug varchar2(1),
					check_for_partials varchar2(1),
					prefetch_enabled varchar2(1),
					prefetch_rule_set varchar2(1),
					status varchar2(16)
					) tablespace MEDISTORE_SMALL";
					&Conn_Do($sel);
				}
				if (! &Check_Table('USC_MIG_OPTIONS')){
					my $sel ="create table medistore.USC_MIG_OPTIONS
					(ROW_ID	NUMBER PRIMARY KEY,
					OPTION_KEY VARCHAR2(128 BYTE),
					OPTION_VALUE VARCHAR2(256 BYTE),
					DESCRIPTION VARCHAR2(256 BYTE)
					) tablespace MEDISTORE_SMALL";
					&Conn_Do($sel);
					
					
					foreach my $key (keys %options){
						$log_queue->enqueue("7&SaveOptions:Post_Mig:Options $key = $options{$key} for $options_descriptions{$key}");
						my $sel = "insert into medistore.USC_MIG_OPTIONS
						(row_id, option_key, option_value, description) values
						($count, '$key', '$options{$key}', '$options_descriptions{$key}' )";
						&Conn_Do($sel);
						$count++;
					}		
				}
				my @res = $conn->selectrow_array("select max( row_id ) from medistore.USC_MIG_OPTIONS");
				my $count = @res[0]+1;
				
									
				foreach my $key (keys %options){
					$log_queue->enqueue("7&SaveOptions:Post_Mig:Options $key = $options{$key} for $options_descriptions{$key}");
					my @res = $conn->selectrow_array("select count(*) from medistore.USC_MIG_OPTIONS where option_key = '$key'");
					if (@res[0] ==0 ){
						my $sel = "insert into medistore.USC_MIG_OPTIONS
						(row_id, option_key, option_value, description) values ($count, '$key', '$options{$key}', '$options_descriptions{$key}')";
						&Conn_Do($sel);
						$count++;
					}
				}	
				
				
				
				if (! &Check_Table('USC_MIG_EVENTS')){
					my $sel = "create table medistore.USC_MIG_EVENTS 
					(ROW_ID NUMBER PRIMARY KEY, 
					EVENT_TIME DATE, 
					EVENT_CODE VARCHAR2(3 BYTE), 
					EVENT_SUB_CODE VARCHAR2(32 BYTE), 
					EVENT_ACK_TIME DATE, 
					EVENT_ACK_USER VARCHAR2(64 BYTE), 
					SOURCE_ID NUMBER, 
					EVENT_DATA CLOB, 
					IGNORE NUMBER,
					SERVER_NAME VARCHAR2(32),
					EVENT_ID NUMBER
					) tablespace MEDISTORE_SMALL ROW STORE COMPRESS ADVANCED";
					&Conn_Do($sel);
					&Make_Seq('USC_MIG_EVN_ROW');
				}
				if (! &Check_Table('USC_MIG_EVENTS_DETAILS')){
					my @events = (["POL","Pool Pending",2],
						["QUE","Queues High",3],
						["AJB","Too Many IR Jobs",2],
						["TBL","Tablespace Low",4],
						["CPU","CPU High",3],
						["DRV","Drive Space",4],
						["RUN","Start Up",1],
						["STP","Shutdown",4],
						["SLO","Slowdown",3],
						["NOR","Normal Running",1],
						["MST","Monitor Start",1],
						["MSP","Monitor Stop",1],
						["EMA","Monitor Email Sent",1],
						["PRC","Process Count Modified",1],
						["SPC","Process Count Modified",1]);
					my $sel = "create table medistore.USC_MIG_EVENTS_DETAILS
					(EVENT_CODE VARCHAR2(3 BYTE) PRIMARY KEY, 
					EVENT_DESCRIPTION VARCHAR2(64 BYTE), 
					EVENT_SEVERITY NUMBER
					) tablespace MEDISTORE_SMALL";
					&Conn_Do($sel);
					&Make_Seq('USC_MIG_EVN_ID');	
					
					my $sel = "insert into medistore.USC_MIG_EVENTS_DETAILS (EVENT_CODE, EVENT_DESCRIPTION, EVENT_SEVERITY)	values (?,?,?)";
					$log_queue->enqueue ("7&DB_Setup: $sel");
					my $sth = $conn->prepare($sel);
					for (my $line_num; $line_num < scalar @events; $line_num ++){
						for (my $i=0; $i< 3; $i++){
							$sth->bind_param($i+1, $events[$line_num][$i]);
						}
						$sth->execute();
					}
											
				}
				if (! &Check_Table('USC_MIG_SCHEDULES')){
					my $sel = "create table medistore.USC_MIG_SCHEDULES
					( row_id number PRIMARY KEY,
					type varchar2(24),
					source_id varchar2(24),
					start_time varchar2(4),
					end_time varchar2(4),
					day_of_the_week varchar2(7),
					rate number,
					processes number
					) tablespace MEDISTORE_SMALL";
					&Conn_Do($sel);
					&Make_Seq('USC_MIG_SCHED_ROWID');	
				} 
				if (! &Check_Table('USC_MIG_TAKE_OVER')){
					my $sel = "create table MEDISTORE.USC_MIG_TAKE_OVER (
						ROW_ID number primary key,
						CALLING_AE varchar2(24),
						CALLED_AE varchar2(24),
						START_DATE date,
						END_DATE date,
						cur_date date,
						CUSTOM_TAG varchar2(8),
						QUERY_LEVEL varchar2(16),
						QUERY_MODEL varchar2(16),
						NUMBER_OF_THREADS number,
						TYPE varchar2(16),
						SPACING_TIME number,
						DAYS_INTERVAL number,
						HOUR_PERIOD number,
						SPEED number,
						STATUS varchar2(24),
						DEST_AE varchar2(24),
						SORT_ORDER varchar2(60),
						STUDY_LIMIT number
					) tablespace MEDISTORE_SMALL";
					&Conn_Do($sel);
					&Make_Seq('USC_MIG_EVN_TAKE_OVER_ROW');						
				}
				
				sub Make_Views {
					my $sel = "create or replace view medistore.usc_mig_status as
						SELECT * FROM (
						select 
							source_id,
							option_key
						from medistore.didb_studies_import i,
						medistore.usc_mig_options o
						where option_key like 'status_%' and
						option_value = study_status
						)
						PIVOT(
							count(*)
							FOR option_key
							IN (
						'status_success' \"SUCCESS\",
						'status_initial' \"TO_GO\",
						'status_partial' \"PARTIAL\",
						'status_pending' \"PENDING\",
						'status_retry' \"RETRY\",
						'status_running' \"RUNNING\",
						'status_failed' \"FAILED\"
							)
						) order by 1";
					&Conn_Do($sel);
						
					$sel = "CREATE OR REPLACE VIEW MEDISTORE.USC_MIG_STATUS_HOUR AS 
						SELECT * FROM (
						select 
						to_char(time_ended, 'DD-HH24') time_ended,
							source_id,
							option_key
						from medistore.didb_studies_import i,
						medistore.usc_mig_options o
						where option_key like 'status_%' and
						time_ended > sysdate -1.3 and
						option_value = study_status 
						)
						PIVOT(
							count(*)
							FOR option_key
							IN (
						'status_success' \"SUCCESS\",
						'status_initial' \"TO_GO\",
						'status_partial' \"PARTIAL\",
						'status_pending' \"PENDING\",
						'status_retry' \"RETRY\",
						'status_running' \"RUNNING\",
						'status_failed' \"FAILED\"
							)
						) order by 1";
										
					&Conn_Do($sel);
					my $sel = "create or replace view medistore.usc_mig_status_twenty as
						SELECT * FROM (
						select 
							source_id,
							option_key
						from medistore.didb_studies_import i,
						medistore.usc_mig_options o
						where option_key like 'status_%' and
						option_value = study_status and
						time_ended > sysdate -1
						)
						PIVOT(
							count(*)
							FOR option_key
							IN (
						'status_success' \"SUCCESS\",
						'status_initial' \"TO_GO\",
						'status_partial' \"PARTIAL\",
						'status_pending' \"PENDING\",
						'status_retry' \"RETRY\",
						'status_running' \"RUNNING\",
						'status_failed' \"FAILED\"
							)
						) order by 1";
					&Conn_Do($sel);
					# Takeover Views
					
					$sel = "create or replace view medistore.usc_mig_take_status as
						SELECT * FROM (
						select 
							source_id,
							option_key
						from medistore.didb_studies_import i,
						medistore.usc_mig_options o
						where option_key like 'takeover_%' and
						option_value = study_status
						)
						PIVOT(
							count(*)
							FOR option_key
							IN (
						'takeover_final' \"SUCCESS\",
						'takeover_initial' \"TO_GO\",
						'takeover_failed' \"FAILED\"
							)
						) order by 1";
						
					&Conn_Do($sel);
					
					$sel = "CREATE OR REPLACE VIEW MEDISTORE.USC_MIG_TAKE_HOUR AS 
						SELECT * FROM (
						select 
						to_char(time_ended, 'DD-HH24') time_ended,
							source_id,
							option_key
						from medistore.didb_studies_import i,
						medistore.usc_mig_options o
						where option_key like 'takeover_%' and
						time_ended > sysdate -1.3 and
						option_value = study_status 
						)
						PIVOT(
							count(*)
							FOR option_key
							IN (
						'takeover_final' \"SUCCESS\",
						'takeover_initial' \"TO_GO\",
						'takeover_failed' \"FAILED\"
							)
						) order by 1";
										
					&Conn_Do($sel);
					
					my $sel = "create or replace view medistore.usc_mig_take_twenty as
						SELECT * FROM (
						select 
							source_id,
							option_key
						from medistore.didb_studies_import i,
						medistore.usc_mig_options o
						where option_key like 'takeover_%' and
						option_value = study_status and
						time_ended > sysdate -1
						)
						PIVOT(
							count(*)
							FOR option_key
							IN (
						'takeover_final' \"SUCCESS\",
						'takeover_initial' \"TO_GO\",
						'takeover_failed' \"FAILED\"
							)
						) order by 1";
					&Conn_Do($sel);		
						
					# Fast Views	
					$sel = "  
						CREATE OR REPLACE VIEW \"MEDISTORE\".\"USC_MIG_FAST_STATUS\" (\"MANAGER\", \"SUCCESS\", \"TO_GO\", \"PENDING\", \"RETRY\", \"RUNNING\", \"FAILED\") AS 
						SELECT \"MANAGER\",\"SUCCESS\",\"TO_GO\",\"PENDING\",\"RETRY\",\"RUNNING\",\"FAILED\" FROM (
						select 
							MANAGER,
							option_key
						from medistore.store_util_path i,
						medistore.usc_mig_options o
						where option_key like 'fast_status_%' and
						option_value = status
						)
						PIVOT(
							count(*)
							FOR option_key
							IN (
						'fast_status_success' \"SUCCESS\",
						'fast_status_initial' \"TO_GO\",
						'fast_status_pending' \"PENDING\",
						'fast_status_retry' \"RETRY\",
						'fast_status_running' \"RUNNING\",
						'fast_status_failed' \"FAILED\"
							)
						) order by 1 
						";
					&Conn_Do($sel);
					
					$sel = "
						CREATE OR REPLACE VIEW \"MEDISTORE\".\"USC_MIG_STATUS_FAST_TWENTY\" (\"MANAGER\", \"SUCCESS\", \"TO_GO\", \"PENDING\", \"RETRY\", \"RUNNING\", \"FAILED\") AS 
						SELECT \"MANAGER\",\"SUCCESS\",\"TO_GO\",\"PENDING\",\"RETRY\",\"RUNNING\",\"FAILED\" FROM (
						select 
							MANAGER,
							option_key
						from medistore.store_util_path i,
						medistore.usc_mig_options o
						where option_key like 'fast_status_%' and
						option_value = status and
						update_time > sysdate -1
						)
						PIVOT(
							count(*)
							FOR option_key
							IN (
						'fast_status_success' \"SUCCESS\",
						'fast_status_initial' \"TO_GO\",
						'fast_status_pending' \"PENDING\",
						'fast_status_retry' \"RETRY\",
						'fast_status_running' \"RUNNING\",
						'fast_status_failed' \"FAILED\"
							)
						) order by 1
						";
						
					&Conn_Do($sel);	
					
				}
				
				sub Make_Seq {
					my $seq_name = uc shift;
					my $sel = "Select count(*) from dba_sequences where sequence_name = '$seq_name' and sequence_owner = 'MEDISTORE'";
					$log_queue->enqueue ("7&DB_Setup: $sel");
					my @res = $conn->selectrow_array($sel);	
					if (@res[0] > 0){&Conn_Do("Drop Sequence medistore.$seq_name");}
					&Conn_Do( 'CREATE SEQUENCE MEDISTORE.'.$seq_name.'  MINVALUE 1 
					   MAXVALUE 999999999999999999999999999 INCREMENT BY 1 START WITH 1 CACHE 20 NOORDER  NOCYCLE');
					
				}
				
				sub Drop_Table {
					my $table = shift;
					
					if (&Check_Table($table)){
						print "Dropping Table $table\n";
						&Conn_Do("Drop Table medistore.$table");
					}
				}
				sub Conn_Do {
					my $sel = shift;
					$log_queue->enqueue ("7&DB_Setup: $sel");
					$conn->do($sel);
				}
				
				sub Check_Table {
					my ($table_name) = @_;
					my $sel = "SELECT COUNT(*) FROM all_tables where owner ='MEDISTORE' and TABLE_NAME = '$table_name'";
					$log_queue->enqueue ("7&DB_Setup: $sel");
					my @res = $conn->selectrow_array($sel);
					return @res[0];
				}
				# Not used at the moment.  
				sub Check_Size{
					my ($size, $name) = @_;
					$name = uc $name;
					my $sel = "select count(*) from all_tab_columns where owner='MEDISTORE' and table_name='$name'";
					$log_queue->enqueue ("7&DB_Setup: $sel");
					my @res = $conn->selectrow_array($sel);		
					return @res[0];			
				}
				
				if ($clean_tables){exit;}
				
			}
		}
		
	}


	sub Send_Mail{
		while (! $exit){
			my $msg = $email_queue->dequeue();
			my ($source, $subject, $body) = split('|',$msg);
			if ($source eq "exit"){last;}
			if (! $options{email_enabled}){
				$log_queue->enqueue("7&Send_Mail:$source: Mail Not Enabled Not Sending: $source, $subject, $body");
				return
			}
			$log_queue->enqueue("7&Send_Mail:$source: $subject: $body");

			try {
				MIME::Lite->send('smtp',$options{email_server},Debug=>0);
				my $message = MIME::Lite -> new (
					From => $options{email_from},
					To  => $options{email_to},
					Cc => $options{email_cc},
					Subject  => $subject,
					Type  =>  'text/html',
					Data => $body,
			);
			$message -> send;
			} catch {
				$log_queue->enqueue("1&Send_Mail:$source: Connection Error Sending Email");
			};
		}
	}
	
	sub Syntax{
		print "
		-h help
		-c Clean out portal tables
		-ini config file name

		Please note this script uses tnsnames for DB resolution run on the machine with the database
		See the INI file for more options
		";
		exit;
	}
	
	sub GetLineOptions{
		&GetOptions(
			'h' => \&Syntax,
			'c' => \$clean_tables,
		);
	}

	sub EndThread{
		my ($source_id, $number) = @_;
		for (my $i=0; $i< $number; $i++){
			$processing_queue{$source_id}->insert(0,"exit:0:0:0:0:EndThread");
		}	
	}
	
	sub CleanIR{
		my $conn =  DBI->connect( "dbi:Oracle:${db_service}", $DB_USERNAME, $DB_USER_PASSWORD ) || sub {print "Can't Open Input Database dbi:Oracle:host=$db_service;sid=$DB_SID, $DB_USERNAME, $DB_USER_PASSWORD";};
		$conn ->{RaiseError} = 1;
		$conn ->{AutoCommit} = 1;
		$conn ->{ora_check_sql} = 0;
		$conn ->{RowCacheSize}  = 16;
		my $sel = "delete from autorouter.commands_data where end_date < sysdate- 1/24 and run_status = 4";
		my $sth = $conn->do($sel);
		$conn->disconnect();
		my $sys = "$imaginet_root\\scripts\\db_tablespace_freespace.pl -automatic";
		`$sys`;
	}
}


&MainLoop;

