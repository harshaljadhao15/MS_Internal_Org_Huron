public class HTTPBinCallout {

    
    public void httpCalloutusingHTTPBinSuccess(){
		Http http = new Http();
        HttpRequest req = new HttpRequest();
        
        // Use /post to inspect headers, body, and args sent by Salesforce
        req.setEndpoint('https://httpbin.org/post');
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/json');
        
        // Sample JSON payload
        Map<String, String> payload = new Map<String, String>{
            'source' => 'Salesforce',
            'status' => 'Testing'
        };
        req.setBody(JSON.serialize(payload));
        
        HttpResponse res = http.send(req);
        System.debug('Status Code: ' + res.getStatusCode());
        System.debug('Response Body: ' + res.getBody());

    }
    
    public void httpCalloutusingHTTPBinMultiple(){
        Http http = new Http();
        HttpRequest req = new HttpRequest();
        
        // Force a 405 Error
        req.setEndpoint('https://httpbin.org');
        req.setMethod('POST');
        
        try {
            HttpResponse res = http.send(req);
            Integer statusCode = res.getStatusCode();
        
            // Explicitly check for non-2xx status codes
            if (statusCode >= 200 && statusCode < 300) {
                System.debug('Success: ' + res.getBody());
            } else if (statusCode == 401 || statusCode == 403) {
                System.debug('Auth Error (' + statusCode + '): Check Named Credential.');
            } else if (statusCode >= 500) {
                System.debug('Server Error (' + statusCode + '): Trigger retry logic or log error.');
            } else {
                System.debug('Client Error (' + statusCode + '): ' + res.getStatus());
            }
        
        } catch (System.CalloutException e) {
            // Only fires on timeouts or network failures, NOT for 400/500 codes
            System.debug('Network/Timeout Exception: ' + e.getMessage());
        }

    }
    
    
        /**
calling from anonymous block use this::
Map<String, Object> orderData = new Map<String, Object>{
    'orderId' => 'ORD-1001',
    'amount' => 250.00,
    'currency' => 'INR'
};
String jsonPayload = JSON.serialize(orderData);

// Call the static method on your IntegrationService class
httpscallouts.sendOrderData('https://httpbin.org/status/500', JSON.serialize(orderData));

**/
    public void sendOrderData(String endpointUrl, String jsonPayload) { 
            
            Http http = new Http();
            HttpRequest req = new HttpRequest();
            
            req.setEndpoint(endpointUrl);
            req.setMethod('POST');
            req.setHeader('Content-Type', 'application/json');
            req.setBody(jsonPayload);
    
            try {
                HttpResponse res = http.send(req);
                Integer code = res.getStatusCode();
    
                if (code >= 200 && code < 300) {
                    System.debug('Success (' + code + '): Payload delivered.');
                } else if (code >= 500) {
                    throw new ServerUnavailableException('Remote server error: ' + code + ' ' + res.getStatus());
                } else {
                    System.debug('Client error (' + code + '): ' + res.getStatus());
                }
    
            } catch (ServerUnavailableException e) {
                System.debug('Handling 5xx Error: ' + e.getMessage());
            } catch (System.CalloutException e) {
                System.debug('Network/Timeout failure: ' + e.getMessage());
            }
    }
    

    
    public class ServerUnavailableException extends Exception {}
}