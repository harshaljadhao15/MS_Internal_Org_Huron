global with sharing class SmartyZipPulseCheck {
    private static final String NAMED_CREDENTIAL = 'callout:Smarty_ZIP';
    private static final String DEFAULT_ZIP = '10001';
    private static final Integer TIMEOUT_MS = 30000;

    global class PulseRequest {
        @InvocableVariable(
            label='ZIP Code'
            description='Optional 5-digit US ZIP code for the read-only lookup. Defaults to 10001 when omitted.'
        )
        global String zipCode;
    }

    global class PulseResult {
        @InvocableVariable(label='Integration Name' description='Always Smarty ZIP.')
        global String integrationName;

        @InvocableVariable(
            label='Verdict'
            description='live when Smarty returns HTTP 200-299. failed for any other status, a timeout, a connection error, or a rejected credential.'
        )
        global String verdict;

        @InvocableVariable(
            label='HTTP Status'
            description='HTTP status code from Smarty. 0 when Salesforce received no HTTP response.'
        )
        global Integer httpStatus;

        @InvocableVariable(
            label='Response Time Milliseconds'
            description='Elapsed callout time in milliseconds. 0 when no callout was sent.'
        )
        global Integer responseTimeMs;

        @InvocableVariable(
            label='Reason'
            description='Short explanation of the verdict. Never includes credentials or the Smarty response body.'
        )
        global String reason;
    }

    @InvocableMethod(
        label='Smarty ZIP Pulse Check'
        description='Checks whether the Smarty ZIP integration is live. Sends one read-only GET lookup through the Smarty ZIP Named Credential, which stores the username and password. Returns live or failed, the HTTP status, and the response time. Does not return credentials or the response body.'
        callout=true
        category='Integrations'
    )
    global static List<PulseResult> checkPulse(List<PulseRequest> requests) {
        List<PulseResult> results = new List<PulseResult>();
        if (requests == null || requests.isEmpty()) {
            results.add(execute(DEFAULT_ZIP));
            return results;
        }

        for (PulseRequest request : requests) {
            String zipCode = request == null || String.isBlank(request.zipCode)
                ? DEFAULT_ZIP
                : request.zipCode.trim();
            results.add(execute(zipCode));
        }
        return results;
    }

    private static PulseResult execute(String zipCode) {
        PulseResult result = new PulseResult();
        result.integrationName = 'Smarty ZIP';
        result.httpStatus = 0;
        result.responseTimeMs = 0;

        if (!Pattern.matches('\\d{5}', zipCode)) {
            result.verdict = 'failed';
            result.reason = 'ZIP code must be 5 digits.';
            return result;
        }

        HttpRequest request = new HttpRequest();
        request.setEndpoint(NAMED_CREDENTIAL + '/lookup?zipcode=' + zipCode);
        request.setMethod('GET');
        request.setTimeout(TIMEOUT_MS);

        Long started = DateTime.now().getTime();
        try {
            HttpResponse response = new Http().send(request);
            result.responseTimeMs = elapsed(started);
            result.httpStatus = response.getStatusCode();
            result.verdict = isLive(result.httpStatus) ? 'live' : 'failed';
            result.reason = reasonForStatus(result.httpStatus);
        } catch (System.CalloutException ex) {
            result.responseTimeMs = elapsed(started);
            result.verdict = 'failed';
            result.reason = 'No response from Smarty ZIP. ' + abbreviate(ex.getMessage());
        }
        return result;
    }

    private static Boolean isLive(Integer statusCode) {
        return statusCode != null && statusCode >= 200 && statusCode < 300;
    }

    private static String reasonForStatus(Integer statusCode) {
        if (isLive(statusCode)) {
            return 'Smarty ZIP returned HTTP ' + statusCode + '.';
        }
        if (statusCode == 401 || statusCode == 403) {
            return 'Smarty ZIP rejected the stored credentials (HTTP ' + statusCode + ').';
        }
        if (statusCode >= 500) {
            return 'Smarty ZIP was unavailable (HTTP ' + statusCode + ').';
        }
        return 'Smarty ZIP returned HTTP ' + statusCode + '.';
    }

    private static Integer elapsed(Long started) {
        return (Integer) (DateTime.now().getTime() - started);
    }

    private static String abbreviate(String message) {
        if (String.isBlank(message)) {
            return 'The callout failed.';
        }
        return message.length() > 240 ? message.substring(0, 240) : message;
    }
}
