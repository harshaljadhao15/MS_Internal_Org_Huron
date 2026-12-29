public with sharing class CertificateStatusSync implements Schedulable, Database.AllowsCallouts {
    private static final String ORG_URL = 'https://hu1795021359112.my.salesforce.com';
    private static final String SIGNING_CERTIFICATE = 'Dummy_MCP_Query_Test';
    private static final String JOB_NAME = 'Certificate Status Sync';
    @TestVisible
    private static final String CRON = '0 0 6 * * ?';

    public void execute(SchedulableContext context) {
        sync();
    }

    public static void scheduleDaily() {
        List<CronTrigger> existing = [
            SELECT Id
            FROM CronTrigger
            WHERE CronJobDetail.Name = :JOB_NAME
        ];
        if (existing.isEmpty()) {
            System.schedule(JOB_NAME, CRON, new CertificateStatusSync());
        }
    }

    public static void sync() {
        String accessToken = requestAccessToken();
        List<Object> certificates = queryCertificates(accessToken);
        upsertStatuses(certificates);
    }

    private static String requestAccessToken() {
        String consumerKey = System.Label.Certificate_Sync_Consumer_Key;
        Long expiresAt = DateTime.now().addMinutes(3).getTime() / 1000;
        String claim = '{"iss":"' + consumerKey
            + '","sub":"' + UserInfo.getUserName()
            + '","aud":"' + ORG_URL
            + '","exp":' + expiresAt + '}';
        String unsigned = base64Url(Blob.valueOf('{"alg":"RS256"}')) + '.' + base64Url(Blob.valueOf(claim));
        String assertion = unsigned + '.' + base64Url(
            Crypto.signWithCertificate('RSA-SHA256', Blob.valueOf(unsigned), SIGNING_CERTIFICATE)
        );

        HttpRequest request = new HttpRequest();
        request.setEndpoint(ORG_URL + '/services/oauth2/token');
        request.setMethod('POST');
        request.setHeader('Content-Type', 'application/x-www-form-urlencoded');
        request.setTimeout(60000);
        request.setBody(
            'grant_type=' + EncodingUtil.urlEncode('urn:ietf:params:oauth:grant-type:jwt-bearer', 'UTF-8')
            + '&assertion=' + EncodingUtil.urlEncode(assertion, 'UTF-8')
        );
        HttpResponse response = new Http().send(request);
        if (response.getStatusCode() != 200) {
            throw new CertificateStatusException('Token request failed with status ' + response.getStatusCode());
        }
        Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(response.getBody());
        String accessToken = (String) body.get('access_token');
        if (String.isBlank(accessToken)) {
            throw new CertificateStatusException('Token request did not return an access token.');
        }
        return accessToken;
    }

    private static List<Object> queryCertificates(String accessToken) {
        List<Object> certificates = new List<Object>();
        String nextPath = '/services/data/v68.0/tooling/query/?q=' + EncodingUtil.urlEncode(
            'SELECT DeveloperName, MasterLabel, ExpirationDate FROM Certificate ORDER BY DeveloperName',
            'UTF-8'
        );
        Integer pageCount = 0;
        while (String.isNotBlank(nextPath) && pageCount < 20) {
            pageCount++;
            HttpRequest request = new HttpRequest();
            request.setEndpoint(ORG_URL + nextPath);
            request.setMethod('GET');
            request.setHeader('Authorization', 'Bearer ' + accessToken);
            request.setHeader('Accept', 'application/json');
            request.setTimeout(60000);
            HttpResponse response = new Http().send(request);
            if (response.getStatusCode() != 200) {
                throw new CertificateStatusException('Certificate query failed with status ' + response.getStatusCode());
            }
            Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(response.getBody());
            List<Object> records = (List<Object>) body.get('records');
            if (records != null) {
                certificates.addAll(records);
            }
            nextPath = (String) body.get('nextRecordsUrl');
        }
        return certificates;
    }

    private static void upsertStatuses(List<Object> certificates) {
        List<Certificate_Status__c> rows = new List<Certificate_Status__c>();
        Set<String> developerNames = new Set<String>();
        for (Object recordObject : certificates) {
            Map<String, Object> record = (Map<String, Object>) recordObject;
            String developerName = (String) record.get('DeveloperName');
            if (String.isBlank(developerName) || developerNames.contains(developerName)) {
                continue;
            }
            developerNames.add(developerName);
            Certificate_Status__c row = new Certificate_Status__c();
            row.Developer_Name__c = developerName;
            String label = (String) record.get('MasterLabel');
            row.Name = String.isBlank(label) ? developerName.left(80) : label.left(80);
            String expiration = (String) record.get('ExpirationDate');
            if (String.isNotBlank(expiration) && expiration.length() >= 10) {
                row.Expiration_Date__c = Date.valueOf(expiration.substring(0, 10));
            }
            rows.add(row);
        }
        if (!rows.isEmpty()) {
            upsert rows Developer_Name__c;
        }
        if (developerNames.isEmpty()) {
            delete [SELECT Id FROM Certificate_Status__c];
        } else {
            delete [SELECT Id FROM Certificate_Status__c WHERE Developer_Name__c NOT IN :developerNames];
        }
    }

    private static String base64Url(Blob value) {
        String encoded = EncodingUtil.base64Encode(value).replace('+', '-').replace('/', '_');
        while (encoded.endsWith('=')) {
            encoded = encoded.substring(0, encoded.length() - 1);
        }
        return encoded;
    }

    public class CertificateStatusException extends Exception {}
}