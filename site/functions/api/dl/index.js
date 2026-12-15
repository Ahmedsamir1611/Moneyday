/* /api/dl with no token: the download route needs one, and this path would otherwise fall
   through to the app's HTML with a 200. Answer it the same way a wrong token is answered. */
import {json} from "../../_lib.js";

export async function onRequest(){
  return json({error:"not found"},404);
}
